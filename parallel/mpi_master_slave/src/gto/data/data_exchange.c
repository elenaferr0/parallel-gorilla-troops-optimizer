#include "../../../include/gto/data/data_exchange.h"

#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <float.h>

void compute_scatter_info(const int pop_size, const int variables_no, const int mpi_size,
                          int *send_counts, int *displs) {
    // For each rank, calculate the size of the buffer it will receive
    // Buffer size per rank = (subpop_size * variables_no) + subpop_size + 1 + variables_no

    // Master (rank 0) receives nothing; only slaves get data.
    send_counts[0] = 0;
    displs[0] = 0;

    int total = 0; // cumulative offset in send buffer (only counts slave segments)
    for (int rank = 1; rank < mpi_size; rank++) {
        const int subpop_size = compute_subpop_size(pop_size, rank, mpi_size);
        send_counts[rank] = compute_buffer_size(subpop_size, variables_no);
        displs[rank] = total;
        total += send_counts[rank];
    }
}

int compute_subpop_size(const int global_pop_size, const int mpi_rank, const int mpi_size) {
    // Treat master (rank 0) as having subpopulation size 0
    if (mpi_rank == 0) return 0;

    int slaves_no = mpi_size - 1;
    // Calculate subpopulation size for a specific slave rank (mpi_rank > 0)
    int base = global_pop_size / slaves_no;
    int remainder = global_pop_size % slaves_no;

    // Map mpi_rank to slave index in [0 .. slaves_no-1]
    int slave_index = mpi_rank - 1;

    int subpop_size = base;
    if (slave_index < remainder) {
        subpop_size++;
    }
    return subpop_size;
}

int compute_buffer_size(const int subpop_size, const int variables_no) {
    // Calculate buffer size for a subpopulation
    // Layout: [positions: subpop_size * variables_no] + [fitness: subpop_size] + [score: 1] + [silverback: variables_no]
    return (subpop_size * variables_no) + subpop_size + 1 + variables_no;
}

// Calculate buffer size for gather direction (slave -> master)
// Includes positions, fitness, silverback_index, silverback_score
int compute_gather_buffer_size(const int subpop_size, const int variables_no) {
    // Layout: [positions: subpop_size * variables_no] + [fitness: subpop_size] + [silverback_index:1] + [silverback_score:1]
    return (subpop_size * variables_no) + subpop_size + 1 + 1;
}

// Slave-side optimization: compute only the receive count for the given rank
int compute_recv_count_for_rank(const int global_pop_size, const int mpi_rank, const int mpi_size,
                                const int variables_no) {
    const int subpop_size = compute_subpop_size(global_pop_size, mpi_rank, mpi_size);
    return compute_buffer_size(subpop_size, variables_no);
}

// Pack slave's updated positions and fitness into a contiguous buffer that the master
// expects when calling MPI_Gatherv. Layout:
// [positions: subpop_size * variables_no] + [fitness: subpop_size] + [silverback_index:1] + [silverback_score:1]
double *pack_slave_subpop(const double *X, const double *pop_fit, const int subpop_size, const int variables_no, const int best_idx, const double best_score) {
    const int buf_size = compute_gather_buffer_size(subpop_size, variables_no);
    double *buf = (double *) malloc((size_t) buf_size * sizeof(double));
    if (!buf) {
        return NULL;
    }

    int idx = 0;
    if (X) {
        const size_t pos_count = (size_t) subpop_size * variables_no;
        memcpy(&buf[idx], X, pos_count * sizeof(double));
        idx += (int) pos_count;
    }

    if (pop_fit) {
        memcpy(&buf[idx], pop_fit, (size_t) subpop_size * sizeof(double));
        idx += subpop_size;
    }

    buf[idx++] = (double) best_idx;
    buf[idx++] = best_score;

    return buf;
}

// Unpack buffer received from master (via MPI_Scatterv) into separate arrays for
// X, pop_fit and silverback. The expected layout is:
// [positions: subpop_size * variables_no] + [fitness: subpop_size] + [silverback_score:1] + [silverback:variables_no]
void unpack_master_subpop(const double *buffer, const int subpop_size, const int variables_no,
                          double **X, double **pop_fit, double **silverback, double *silverback_score) {
    if (!buffer) {
        *X = NULL;
        *pop_fit = NULL;
        *silverback = NULL;
        if (silverback_score) *silverback_score = DBL_MAX; // sentinel: no silverback provided
        return;
    }

    int idx = 0;

    const int pos_count = subpop_size * variables_no;
    if (pos_count > 0) {
        *X = (double *) malloc((size_t) pos_count * sizeof(double));
        if (*X) {
            memcpy(*X, &buffer[idx], (size_t) pos_count * sizeof(double));
        } else {
            fprintf(stderr, "unpack_master_subpop: failed to allocate X\n");
        }
    } else {
        *X = NULL;
    }
    idx += pos_count;

    if (subpop_size > 0) {
        *pop_fit = (double *) malloc((size_t) subpop_size * sizeof(double));
        if (*pop_fit) {
            memcpy(*pop_fit, &buffer[idx], (size_t) subpop_size * sizeof(double));
        } else {
            fprintf(stderr, "unpack_master_subpop: failed to allocate pop_fit\n");
        }
    } else {
        *pop_fit = NULL;
    }
    idx += subpop_size;

    if (silverback_score) {
        *silverback_score = buffer[idx];
    }
    idx += 1;

    if (variables_no > 0) {
        *silverback = (double *) malloc((size_t) variables_no * sizeof(double));
        if (*silverback) {
            memcpy(*silverback, &buffer[idx], (size_t) variables_no * sizeof(double));
        } else {
            fprintf(stderr, "unpack_master_subpop: failed to allocate silverback\n");
        }
    } else {
        *silverback = NULL;
    }
}
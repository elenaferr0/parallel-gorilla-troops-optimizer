#include "gto/master.h"
#include "gto/init.h"
#include "gto/data/data_exchange.h"
#include <float.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <mpi.h>
#include <unistd.h>

#include "utils/mpi_checked.h"

void GTO_master(const EvolutionParams *params, double *silverback, double *silverback_score,
                int *convergence_iterations, double *convergence_values, int *num_stored, const int variables_no, double *exec_timings, int n_threads) {
    // 0. Initialization
    *silverback_score = DBL_MAX;

    int mpi_rank, mpi_size;
    CHECKED(MPI_Comm_rank(MPI_COMM_WORLD, &mpi_rank));
    CHECKED(MPI_Comm_size(MPI_COMM_WORLD, &mpi_size));

    const int pop_size = params->global_population_size;

    // Allocate memory for population and temporary population
    double *X = malloc(pop_size * variables_no * sizeof(double));
    double *GX = malloc(pop_size * variables_no * sizeof(double));
    double *pop_fit = malloc(pop_size * sizeof(double));
    double *mean_GX = malloc(variables_no * sizeof(double));

    if (!X || !GX || !pop_fit || !mean_GX) {
        fprintf(stderr, "Memory allocation failed.\n");
        free(X);
        free(GX);
        free(pop_fit);
        free(mean_GX);
        CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
        return;
    }

    initialization(X, pop_size, variables_no, params->dataset_path);
    // initialization is only called by the master process so there's no need for MPI_Barrier here
    exec_timings[1] = MPI_Wtime();

    // Do not compute fitness on the master: initialize fitness to DBL_MAX so slaves will evaluate them locally
    for (int i = 0; i < pop_size; i++) {
        pop_fit[i] = DBL_MAX;
    }

    // Copy initial X to GX
    for (int i = 0; i < pop_size * variables_no; i++) {
        GX[i] = X[i];
    }

    // Prepare scatter info (send counts and displacements for each rank)
    int *send_counts = (int *) malloc(mpi_size * sizeof(int));
    int *displs = (int *) malloc(mpi_size * sizeof(int));
    if (!send_counts || !displs) {
        fprintf(stderr, "Memory allocation failed for scatter info\n");
        free(X);
        free(GX);
        free(pop_fit);
        free(mean_GX);
        free(send_counts);
        free(displs);
        CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
        return;
    }

    compute_scatter_info(pop_size, variables_no, mpi_size, send_counts, displs, n_threads);

    // Prepare gather info (only positions and fitness, no silverback)
    int *gather_counts = (int *) malloc(mpi_size * sizeof(int));
    int *gather_displs = (int *) malloc(mpi_size * sizeof(int));
    if (!gather_counts || !gather_displs) {
        fprintf(stderr, "Memory allocation failed for gather info\n");
        free(X);
        free(GX);
        free(pop_fit);
        free(mean_GX);
        free(send_counts);
        free(displs);
        free(gather_counts);
        free(gather_displs);
        CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
        return;
    }

    int gather_total_size = 0;
    #pragma omp parallel for reduction(+:gather_total_size) num_threads(n_threads)
    for (int rank = 0; rank < mpi_size; rank++) {
        const int subpop_size = compute_subpop_size(pop_size, rank, mpi_size);
        gather_counts[rank] = compute_gather_buffer_size(subpop_size, variables_no);
        gather_displs[rank] = gather_total_size;
        gather_total_size += gather_counts[rank];
    }
    // Master sends nothing
    gather_counts[0] = 0;
    // Recalculate gather_total_size and gather_displs
    gather_total_size = 0;
    for (int rank = 0; rank < mpi_size; rank++) {
        gather_displs[rank] = gather_total_size;
        gather_total_size += gather_counts[rank];
    }

    // Allocate arrays for slave silverbacks
    int *slave_silverback_idxs = (int *) malloc((mpi_size - 1) * sizeof(int));
    double *slave_silverback_scores = (double *) malloc((mpi_size - 1) * sizeof(double));
    if (!slave_silverback_idxs || !slave_silverback_scores) {
        fprintf(stderr, "Memory allocation failed for slave silverback arrays\n");
        free(X);
        free(GX);
        free(pop_fit);
        free(mean_GX);
        free(send_counts);
        free(displs);
        free(gather_counts);
        free(gather_displs);
        CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
    }

    int conv_index = 0;
    int step = params->max_iter / 100;
    if (step == 0) step = 1;

    for (int it = 1; it <= params->max_iter; it++) {

        // 1. Distribution (Scatter): pack all subpopulations into one buffer
        int packed_size = 0;
        double *send_buffer = pack_all_subpops(X, pop_fit, silverback, *silverback_score,
                                               pop_size, variables_no, mpi_size, &packed_size, n_threads);
        if (!send_buffer) {
            fprintf(stderr, "pack_all_subpops failed: cannot allocate send buffer\n");
            CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
        }
        // Validate send_counts/displs vs packed buffer size to avoid MPI truncation
        int sum_send_counts = 0;
        for (int r = 0; r < mpi_size; r++) {
            sum_send_counts += send_counts[r];
        }

        if (sum_send_counts != packed_size) {
            fprintf(stderr, "Mismatch: sum(send_counts)=%d but packed_size=%d. Aborting to avoid MPI truncation.\n",
                    sum_send_counts, packed_size);
            free(send_buffer);
            CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
        }
        // scatter using MPI_DOUBLE since send_counts/displs are counts of doubles
        // Root does not receive data (recvcount=0), slaves will receive their segments
        MPI_Scatterv(send_buffer, send_counts, displs, MPI_DOUBLE,
                     NULL, 0, MPI_DOUBLE, 0, MPI_COMM_WORLD);
        free(send_buffer);

        // 5. Collection (Gather): receive updated positions and fitness from all slaves (no silverback)
        double *recv_buffer = (double *) malloc(gather_total_size * sizeof(double));
        if (!recv_buffer) {
            fprintf(stderr, "Memory allocation failed for gather recv_buffer\n");
            CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
        }

        // gather using MPI_DOUBLE since gather_counts/gather_displs are counts of doubles
        MPI_Gatherv(NULL, 0, MPI_DOUBLE,
                    recv_buffer, gather_counts, gather_displs, MPI_DOUBLE, 0, MPI_COMM_WORLD);

        // Unpack received data from slaves back into X and pop_fit (gather only contains positions+fitness)
        unpack_all_subpops(recv_buffer, X, pop_fit, pop_size, variables_no, mpi_size, n_threads, slave_silverback_idxs, slave_silverback_scores);

        // Update global silverback by looking at silverbacks from all slaves
        for (int s = 0; s < mpi_size - 1; s++) {
            if (slave_silverback_scores[s] < *silverback_score) {
                *silverback_score = slave_silverback_scores[s];
                int best_idx = slave_silverback_idxs[s];
                for (int j = 0; j < variables_no; j++) {
                    silverback[j] = X[best_idx * variables_no + j];
                }
            }
        }
        free(recv_buffer);

        // Align logging with the island implementation: store convergence at coarse steps and print full-precision message
        if (it % step == 0 || it == params->max_iter) {
            convergence_iterations[conv_index] = it;
            convergence_values[conv_index] = *silverback_score;
            conv_index++;
            printf("In Iteration %d, best estimation of the global optimum is %4.18f \n", it, *silverback_score);
        }
    }

    *num_stored = conv_index;

    free(X);
    free(GX);
    free(pop_fit);
    free(mean_GX);
    free(send_counts);
    free(displs);
    free(gather_counts);
    free(gather_displs);
    free(slave_silverback_idxs);
    free(slave_silverback_scores);
}

// Pack all subpopulations into a single send buffer for scatterv
double *pack_all_subpops(const double *X, const double *pop_fit, const double *silverback,
                         const double silverback_score, const int pop_size, const int variables_no,
                         const int mpi_size, int *out_packed_size, int n_threads) {
    // Calculate total buffer size needed
    int total_size = 0;
    // Only pack slave ranks (1...mpi_size-1). Master (rank 0) receives nothing.
    for (int rank = 1; rank < mpi_size; rank++) {
        const int subpop_size = compute_subpop_size(pop_size, rank, mpi_size);
        total_size += compute_buffer_size(subpop_size, variables_no);
    }

    double *send_buffer = (double *) malloc(total_size * sizeof(double));
    if (!send_buffer) {
        fprintf(stderr, "Memory allocation failed in pack_all_subpopulations\n");
        return NULL;
    }

    int *offsets = (int *) malloc(mpi_size * sizeof(int));
    if (!offsets) {
        fprintf(stderr, "Memory allocation failed for offsets\n");
        free(send_buffer);
        return NULL;
    }

    int *start_indices = (int *) malloc(mpi_size * sizeof(int));
    if (!start_indices) {
        fprintf(stderr, "Memory allocation failed for start_indices\n");
        free(send_buffer);
        free(offsets);
        return NULL;
    }
    offsets[0] = 0;
    start_indices[0] = 0;
    int offset = 0;
    for (int rank = 1; rank < mpi_size; rank++) {
        offsets[rank] = offset;
        offset += compute_buffer_size(compute_subpop_size(pop_size, rank, mpi_size), variables_no);
        start_indices[rank] = start_indices[rank-1] + compute_subpop_size(pop_size, rank-1, mpi_size);
    }

    #pragma omp parallel for num_threads(n_threads)
    for (int rank = 1; rank < mpi_size; rank++) {
        const int subpop_size = compute_subpop_size(pop_size, rank, mpi_size);
        int buffer_idx = offsets[rank];
        const int start_idx = start_indices[rank];

        // Copy gorilla positions for this rank
        memcpy(&send_buffer[buffer_idx], &X[start_idx * variables_no], subpop_size * variables_no * sizeof(double));
        buffer_idx += subpop_size * variables_no;

        // Copy gorilla fitness for this rank
        memcpy(&send_buffer[buffer_idx], &pop_fit[start_idx], subpop_size * sizeof(double));
        buffer_idx += subpop_size;

        // Copy silverback score (same for all)
        send_buffer[buffer_idx++] = silverback_score;

        // Copy silverback position (same for all)
        memcpy(&send_buffer[buffer_idx], silverback, variables_no * sizeof(double));
    }

    free(offsets);
    free(start_indices);

    *out_packed_size = total_size; // Return the packed size via out parameter

    return send_buffer;
}

// Unpack all subpopulations from gathered buffer (only positions and fitness) back into master's X and pop_fit arrays
void unpack_all_subpops(const double *recv_buffer, double *X, double *pop_fit,
                                           const int pop_size, const int variables_no, const int mpi_size, int n_threads,
                                           int *slave_silverback_idxs, double *slave_silverback_scores) {
    int *buffer_offsets = (int *) malloc(mpi_size * sizeof(int));
    if (!buffer_offsets) {
        fprintf(stderr, "Memory allocation failed for buffer_offsets\n");
        return;
    }

    int *start_indices = (int *) malloc(mpi_size * sizeof(int));
    if (!start_indices) {
        fprintf(stderr, "Memory allocation failed for start_indices\n");
        free(buffer_offsets);
        return;
    }

    buffer_offsets[0] = 0;
    start_indices[0] = 0;
    for (int rank = 1; rank < mpi_size; rank++) {
        const int prev_subpop_size = compute_subpop_size(pop_size, rank-1, mpi_size);
        buffer_offsets[rank] = buffer_offsets[rank-1] + compute_gather_buffer_size(prev_subpop_size, variables_no);
        start_indices[rank] = start_indices[rank-1] + prev_subpop_size;
    }

    #pragma omp parallel for num_threads(n_threads)
    for (int rank = 0; rank < mpi_size; rank++) {
        const int subpop_size = compute_subpop_size(pop_size, rank, mpi_size);
        int buffer_idx = buffer_offsets[rank];
        const int start_idx = start_indices[rank];

        // Copy gorilla positions
        memcpy(&X[start_idx * variables_no], &recv_buffer[buffer_idx], subpop_size * variables_no * sizeof(double));
        buffer_idx += subpop_size * variables_no;

        // Copy gorilla fitness
        memcpy(&pop_fit[start_idx], &recv_buffer[buffer_idx], subpop_size * sizeof(double));
        buffer_idx += subpop_size;

        if (rank > 0) {
            int slave_idx = rank - 1;
            slave_silverback_idxs[slave_idx] = (int) recv_buffer[buffer_idx++];
            slave_silverback_scores[slave_idx] = recv_buffer[buffer_idx++];
        }
    }

    free(buffer_offsets);
    free(start_indices);
}
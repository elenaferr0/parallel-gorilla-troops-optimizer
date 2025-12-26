#ifndef PARALLEL_HYBRID_MASTER_SLAVE_DATA_EXCHANGE_H
#define PARALLEL_HYBRID_MASTER_SLAVE_DATA_EXCHANGE_H

#include <mpi.h>

// Compute send counts and displacements for MPI_Scatterv
// Handles unequal distribution when population size is not divisible by number of processes
void compute_scatter_info(int pop_size, int variables_no, int mpi_size,
                          int *send_counts, int *displs, int n_threads);

// Calculate subpopulation size for a specific rank
int compute_subpop_size(int global_pop_size, int mpi_rank, int mpi_size);

// Calculate total buffer size needed for a subpopulation (scatter direction)
// Buffer layout: [positions] + [fitness] + [silverback_score] + [silverback_position]
int compute_buffer_size(int subpop_size, int variables_no);

// Calculate buffer size for gather direction (slave -> master)
// Only includes positions and fitness, excludes silverback data
int compute_gather_buffer_size(int subpop_size, int variables_no);

// Slave-side optimization: compute only the receive count (number of doubles) that
// this particular rank will receive from MPI_Scatterv. This avoids allocating and
// computing the full send_counts/displs arrays on non-root processes.
int compute_recv_count_for_rank(int global_pop_size, int mpi_rank, int mpi_size, int variables_no);

// Pack slave's updated positions and fitness into a contiguous buffer that the master
// expects when calling MPI_Gatherv. Layout:
// [positions: subpop_size * variables_no] + [fitness: subpop_size] + [silverback_index:1] + [silverback_score:1]
double *pack_slave_subpop(const double *X, const double *pop_fit, int subpop_size, int variables_no, int best_idx, double best_score);

// Unpack buffer received from master (via MPI_Scatterv) into separate arrays for
// X, pop_fit and silverback. The expected layout is:
// [positions: subpop_size * variables_no] + [fitness: subpop_size] + [silverback_score:1] + [silverback:variables_no]
void unpack_master_subpop(const double *buffer, int subpop_size, int variables_no,
                          double **X, double **pop_fit, double **silverback, double *silverback_score);

#endif // PARALLEL_HYBRID_MASTER_SLAVE_DATA_EXCHANGE_H
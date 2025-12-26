#ifndef PARALLEL_HYBRID_MASTER_SLAVE_MASTER_H
#define PARALLEL_HYBRID_MASTER_SLAVE_MASTER_H
#include "data/evolution_params.h"
#include <mpi.h>

void GTO_master(const EvolutionParams *params, double *silverback, double *silverback_score,
                int *convergence_iterations, double *convergence_values, int *num_stored,
                int variables_no, double *exec_timings, int n_threads);

// Pack all subpopulations for scatter
double *pack_all_subpops(const double *X, const double *pop_fit, const double *silverback,
                         double silverback_score, int pop_size, int variables_no,
                         int mpi_size, int *out_packed_size, int n_threads);

// Unpack gathered subpopulations back into master's arrays
void unpack_all_subpops(const double *recv_buffer, double *X, double *pop_fit,
                        int pop_size, int variables_no, int mpi_size, int n_threads,
                        int *slave_silverback_idxs, double *slave_silverback_scores);

// Unpack gathered subpopulations (gather-only layout: positions + fitness)
void unpack_all_subpopulations_from_gather(const double *recv_buffer, double *X, double *pop_fit,
                                           int pop_size, int variables_no, int mpi_size);

#endif //PARALLEL_HYBRID_MASTER_SLAVE_MASTER_H
#ifndef PARALLEL_HYBRID_MASTER_SLAVE_SLAVE_H
#define PARALLEL_HYBRID_MASTER_SLAVE_SLAVE_H

#include "data/evolution_params.h"
#include <mpi.h>

#include "data/data_exchange.h"

// Accepts:
//  - convergence_iterations: buffer to record iteration numbers
//  - convergence_values: buffer to record per-iteration local bests
//  - num_stored: number of stored points
//  - silverback: buffer length = variables_no to write the final local best position
//  - silverback_score: pointer to write the final local best score
//  - n_threads: number of OpenMP threads to use for parallel regions
void GTO_slave(const EvolutionParams *params, int variables_no, int mpi_rank, int mpi_size,
               int *convergence_iterations, double *convergence_values, int *num_stored, double *silverback,
               double *silverback_score, int n_threads);

#endif //PARALLEL_HYBRID_MASTER_SLAVE_SLAVE_H
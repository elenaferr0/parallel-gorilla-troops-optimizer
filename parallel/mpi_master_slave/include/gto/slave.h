#ifndef PARALLEL_MPI_MASTER_SLAVE_SLAVE_H
#define PARALLEL_MPI_MASTER_SLAVE_SLAVE_H

#include "data/evolution_params.h"
#include <mpi.h>

#include "data/data_exchange.h"

// Accepts:
//  - convergence_iterations: buffer to record iteration numbers
//  - convergence_values: buffer to record per-iteration local bests
//  - num_stored: number of stored points
//  - silverback: buffer length = variables_no to write the final local best position
//  - silverback_score: pointer to write the final local best score
//  - exec_timings: buffer to record execution timings
void GTO_slave(const EvolutionParams *params, int variables_no, int mpi_rank, int mpi_size,
               int *convergence_iterations, double *convergence_values, int *num_stored, double *silverback,
               double *silverback_score, double *exec_timings, int n_threads);

#endif //PARALLEL_MPI_MASTER_SLAVE_SLAVE_H
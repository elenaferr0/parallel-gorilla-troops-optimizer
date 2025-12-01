#ifndef PARALLEL_HYBRID_ISLAND_GORILLA_TROOPS_OPTIMIZER_H
#define PARALLEL_HYBRID_ISLAND_GORILLA_TROOPS_OPTIMIZER_H
#include <mpi.h>
#include "evolution_params.h"

void GTO(int pop_size, const EvolutionParams *params, int variables_no,
         double *silverback_score, double *silverback, int *convergence_iterations, double *convergence_values,
         int *num_stored,
         int mpi_size, int mpi_rank);

void build_silverback_type(const double *silverback, const double *silverback_score, int variables_no,
                           MPI_Datatype *out);

void apply_immigration_policy(int pop_size, int variables_no, double *silverback_score, double *silverback, double *X,
                              double *GX, double *pop_fit, const double *recv_silverback);

#endif // PARALLEL_HYBRID_ISLAND_GORILLA_TROOPS_OPTIMIZER_H
#ifndef PARALLEL_MPI_ISLAND_OBJECTIVE_FUNCTION_H
#define PARALLEL_MPI_ISLAND_OBJECTIVE_FUNCTION_H

// Objective function: returns a scalar fitness for vector x of length variables_no
double objective_function(const double *x, int variables_no, int n_threads);

#endif // PARALLEL_MPI_ISLAND_OBJECTIVE_FUNCTION_H
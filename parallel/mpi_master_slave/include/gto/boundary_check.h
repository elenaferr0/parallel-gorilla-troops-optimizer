#ifndef PARALLEL_MPI_ISLAND_BOUNDARY_CHECK_H
#define PARALLEL_MPI_ISLAND_BOUNDARY_CHECK_H

// Enforce bounds on population matrix X (row-major)
void boundary_check(double *X, int pop_size, int variables_no, double lb, double ub, int n_threads);

#endif // PARALLEL_MPI_ISLAND_BOUNDARY_CHECK_H
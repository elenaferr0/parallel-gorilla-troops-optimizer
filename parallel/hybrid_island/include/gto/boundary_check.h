#ifndef PARALLEL_HYBRID_ISLAND_BOUNDARY_CHECK_H
#define PARALLEL_HYBRID_ISLAND_BOUNDARY_CHECK_H

// Enforce bounds on population matrix X (row-major)
void boundary_check(double *X, int pop_size, int variables_no, double lb, double ub);

#endif // PARALLEL_HYBRID_ISLAND_BOUNDARY_CHECK_H
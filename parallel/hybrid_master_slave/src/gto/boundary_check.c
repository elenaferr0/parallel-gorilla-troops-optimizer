#include "gto/boundary_check.h"
#include <omp.h>

// Function to check and enforce boundary limits
// X: population matrix (pop_size x variables_no)
// lb, ub: lower and upper bounds (scalars in this case, based on main.m)
void boundary_check(double *X, const int pop_size, const int variables_no, const double lb, const double ub, int n_threads) {
    #pragma omp parallel for collapse(2) num_threads(n_threads)
    for (int i = 0; i < pop_size; i++) {
        for (int j = 0; j < variables_no; j++) {
            const int index = i * variables_no + j;
            if (X[index] > ub) {
                X[index] = ub;
            } else if (X[index] < lb) {
                X[index] = lb;
            }
        }
    }
}
#include "gto/objective_function.h"

// Objective function: Rosenbrock function
double objective_function(const double *x, int variables_no) {
    double sum = 0.0;

    // The sum runs from i = 1 to n-1 (0-based indexing: i=0 to variables_no - 2)
    #pragma omp parallel for reduction(+:sum) default(none) shared(x, variables_no)
    for (int i = 0; i < variables_no - 1; ++i) {
        const double xi = x[i];
        const double xi_plus_1 = x[i + 1];

        // (x_{i+1} - x_i^2)
        const double term1 = xi_plus_1 - (xi * xi);

        // (1 - x_i)
        const double term2 = 1.0 - xi;

        // 100 * (x_{i+1} - x_i^2)^2 + (1 - x_i)^2
        sum += (100.0 * term1 * term1) + (term2 * term2);
    }

    return sum;
}
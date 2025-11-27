#include "gto/objective_function.h"
#include <math.h>

// Objective function: sum of squares
double objective_function(const double* x, const int variables_no) {
    double sum = 0.0;
    for (int i = 0; i < variables_no; i++) {
        sum += x[i] * x[i];
    }
    return sum;
}

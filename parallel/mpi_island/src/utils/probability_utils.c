#include "utils/probability_utils.h"
#include <math.h>
#include <stdlib.h>

// Implementation of Box-Muller transform for randn()
// Note: This implementation is simplified and only computes one value per call.
// A more efficient version would compute two values and store one for the next call.
double randn() {
    double u1, u2;
    // Generate two uniform random numbers (must be non-zero)
    do {
        u1 = unif_0_1();
    } while (u1 == 0.0);
    u2 = unif_0_1();

    // Box-Muller transform
    double z0 = sqrt(-2.0 * log(u1)) * cos(2.0 * M_PI * u2);
    // z1 = sqrt(-2.0 * log(u1)) * sin(2.0 * M_PI * u2); // We only need one
    return z0;
}

// Helper for generating uniform random number in [0, 1]
double unif_0_1(void) {
    return (double) rand() / RAND_MAX;
}

// Helper for generating uniform random number in [a, b]
double unif_in(double a, double b) {
    if (b < a) {
        // Swap to ensure a <= b
        const double tmp = a;
        a = b;
        b = tmp;
    }
    return unif_0_1() * (b - a) + a;
}
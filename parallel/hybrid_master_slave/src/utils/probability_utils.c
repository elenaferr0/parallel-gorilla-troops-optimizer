#include "utils/probability_utils.h"
#include <math.h>
#include <stdlib.h>
#include <time.h>

double unif_0_1() {
    return (double) rand() / RAND_MAX;
}

double randn() {
    double s, u1, u2, v1;

    do {
        u1 = unif_0_1() * 2.0 - 1.0;
        u2 = unif_0_1() * 2.0 - 1.0;
        s = u1 * u1 + u2 * u2;
    } while (s >= 1.0 || s == 0.0);

    s = sqrt(-2.0 * log(s) / s);
    v1 = u1 * s;
    return v1;
}

// Function to generate a random number between -a and a
double unif_in(double a, double b) {
    return a + (b - a) * unif_0_1();
}
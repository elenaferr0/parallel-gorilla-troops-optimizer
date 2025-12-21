#include "utils/probability_utils.h"
#include <math.h>
#include <stdlib.h>
#include <omp.h>
#include <time.h>

// Thread-local random state for thread-safe RNG
//OpenMP 4.5+ threadprivate directive for thread-local storage
static unsigned int rng_state = 0;
#pragma omp threadprivate(rng_state)

// Initialize thread-local RNG state (call once per thread before using RNG functions)
static void init_thread_rng(void) {
    if (rng_state == 0) {
        // Initialize with a unique seed per thread based on thread ID and time
        int thread_id = omp_get_thread_num();
        rng_state = (unsigned int)(time(NULL) + thread_id * 12345 + 6789);
    }
}

// Linear congruential generator (thread-safe, per-thread state)
static double rand_thread_safe(void) {
    // LCG parameters (standard glibc values)
    const unsigned int a = 1103515245;
    const unsigned int c = 12345;
    const unsigned int m = 2147483648; // 2^31

    rng_state = (a * rng_state + c) % m;
    return (double)rng_state / (double)m;
}

// Implementation of Box-Muller transform for randn()
// Note: This implementation is simplified and only computes one value per call.
// A more efficient version would compute two values and store one for the next call.
double randn() {
    init_thread_rng();
    double u1, u2;
    // Generate two uniform random numbers (must be non-zero)
    do {
        u1 = rand_thread_safe();
    } while (u1 == 0.0);
    u2 = rand_thread_safe();

    // Box-Muller transform
    double z0 = sqrt(-2.0 * log(u1)) * cos(2.0 * M_PI * u2);
    // z1 = sqrt(-2.0 * log(u1)) * sin(2.0 * M_PI * u2); // We only need one
    return z0;
}

// Helper for generating uniform random number in [0, 1]
double unif_0_1(void) {
    init_thread_rng();
    return rand_thread_safe();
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
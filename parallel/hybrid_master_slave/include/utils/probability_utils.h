#ifndef PARALLEL_MPI_ISLAND_PROBABILITY_UTILS_H
#define PARALLEL_MPI_ISLAND_PROBABILITY_UTILS_H

// Implementation of Box-Muller transform for randn()
// Note: This implementation is simplified and only computes one value per call.
// A more efficient version would compute two values and store one for the next call.
double randn();

// Return a uniform random number in [0,1]
double unif_0_1(void);

// Return a uniform random number in [a,b]
double unif_in(double a, double b);

#endif //PARALLEL_MPI_ISLAND_PROBABILITY_UTILS_H
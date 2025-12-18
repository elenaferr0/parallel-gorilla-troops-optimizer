// Function to calculate the mean of each column of a 2D array (simulated by 1D array)
// X: input matrix (rows x cols)
// mean_vector: output vector (size cols)
#include "gto/column_mean.h"
#include <omp.h>

void column_mean(const double *X, int rows, int cols, double *mean_vector, int n_threads) {
    #pragma omp parallel for default(none) shared(X, rows, cols, mean_vector) num_threads(n_threads)
    for (int j = 0; j < cols; j++) {
        double sum = 0.0;
        for (int i = 0; i < rows; i++) {
            // Access element X[i, j]
            sum += X[i * cols + j];
        }
        mean_vector[j] = sum / (double) rows;
    }
}
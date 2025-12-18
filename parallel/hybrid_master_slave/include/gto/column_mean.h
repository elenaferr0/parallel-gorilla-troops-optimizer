#ifndef PARALLEL_MPI_ISLAND_COLUMN_MEAN_H
#define PARALLEL_MPI_ISLAND_COLUMN_MEAN_H

void column_mean(const double *X, int rows, int cols, double *mean_vector, int n_threads);

#endif // PARALLEL_MPI_ISLAND_COLUMN_MEAN_H
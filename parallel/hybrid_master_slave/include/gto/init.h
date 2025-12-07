#ifndef PARALLEL_MPI_ISLAND_INIT_H
#define PARALLEL_MPI_ISLAND_INIT_H

// Initialize population matrix X (row-major) of size pop_size x variables_no
// If dataset_path is non-NULL, initialization will read the CSV and fill X from it.
void initialization(double *X, int pop_size, int variables_no, double ub, double lb, const char *dataset_path);

int read_dataset_csv(const char *path, double *X, int pop_size, int variables_no);

#endif // PARALLEL_MPI_ISLAND_INIT_H
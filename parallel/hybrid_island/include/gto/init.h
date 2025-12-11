#ifndef HYBRID_ISLAND_INIT_H
#define HYBRID_ISLAND_INIT_H

// Initialize population matrix X (row-major) of size pop_size x variables_no
// If dataset_path is non-NULL, initialization will read the CSV and fill X from it.
void initialization(double *X, int pop_size, int variables_no, const char *dataset_path, int start_row);

int read_dataset_csv(const char *path, double *X, int pop_size, int variables_no, int start_row);
#endif // HYBRID_ISLAND_INIT_H
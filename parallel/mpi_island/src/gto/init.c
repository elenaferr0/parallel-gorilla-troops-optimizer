#include <stdlib.h>
#include "gto/init.h"
#include "utils/probability_utils.h"
#include <stdio.h>
#include <string.h>
#include <errno.h>
#include <mpi.h>


// Function to initialize the population
// X: pre-allocated population matrix (pop_size x variables_no)
void initialization(double *X, const int pop_size, const int variables_no, const char *dataset_path, const int start_row) {
    if (dataset_path == NULL || dataset_path[0] == '\0') {
        fprintf(stderr, "Error: dataset CSV path not provided.\n");
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
    const int rows = read_dataset_csv(dataset_path, X, pop_size, variables_no, start_row);
    if (rows < 0) {
        fprintf(stderr, "Error: could not read dataset '%s': %s\n", dataset_path, strerror(errno));
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
    if (rows < pop_size) {
        fprintf(stderr, "Error: dataset contains fewer rows (%d) than pop_size (%d) starting from row %d.\n", rows, pop_size, start_row);
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
}

// Helper: read CSV file at `path` and populate X (row-major).
// Returns number of rows read on success (>=0), or -1 on error (file open/read error).
int read_dataset_csv(const char *path, double *X, const int pop_size, const int variables_no, const int start_row) {
    if (path == NULL || path[0] == '\0') return -1;
    FILE *f = fopen(path, "r");
    if (!f) return -1;
    char *line = NULL;
    size_t len = 0;
    ssize_t read;
    int row = 0;
    // Skip rows until start_row
    while (row < start_row && (read = getline(&line, &len, f)) != -1) {
        row++;
    }
    // Read data rows
    while ((read = getline(&line, &len, f)) != -1 && row < pop_size + start_row) {
        while (read > 0 && (line[read - 1] == '\n' || line[read - 1] == '\r')) line[--read] = '\0';
        const char *token = strtok(line, ",");
        int col = 0;
        while (token != NULL && col < variables_no) {
            double v = strtod(token, NULL);
            X[(row - start_row) * variables_no + col] = v;
            col++;
            token = strtok(NULL, ",");
        }
        row++;
    }
    free(line);
    fclose(f);
    return row - start_row;
}
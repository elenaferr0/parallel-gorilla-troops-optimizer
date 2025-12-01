#include <stdlib.h>
#include "gto/init.h"
#include "utils/probability_utils.h"
#include <stdio.h>
#include <string.h>
#include <errno.h>

// X: pre-allocated population matrix (pop_size x variables_no)
// Note: Assumes scalar lb/ub as in main.m
void initialization(double *X, const int pop_size, const int variables_no, const double ub, const double lb,
                    const char *dataset_path) {
    if (dataset_path == NULL || dataset_path[0] == '\0') {
        fprintf(stderr, "Error: dataset CSV path not provided.\n");
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
    int rows = read_dataset_csv(dataset_path, X, pop_size, variables_no);
    if (rows < 0) {
        fprintf(stderr, "Error: could not read dataset '%s': %s\n", dataset_path, strerror(errno));
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
    if (rows < pop_size) {
        fprintf(stderr, "Error: dataset contains fewer rows (%d) than pop_size (%d).\n", rows, pop_size);
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
}

int read_dataset_csv(const char *path, double *X, const int pop_size, const int variables_no) {
    if (path == NULL || path[0] == '\0') return -1;
    FILE *f = fopen(path, "r");
    if (!f) return -1;
    char *line = NULL;
    size_t len = 0;
    ssize_t read;
    int row = 0;
    while ((read = getline(&line, &len, f)) != -1 && row < pop_size) {
        while (read > 0 && (line[read - 1] == '\n' || line[read - 1] == '\r')) line[--read] = '\0';
        char *token = strtok(line, ",");
        int col = 0;
        while (token != NULL && col < variables_no) {
            double v = strtod(token, NULL);
            X[row * variables_no + col] = v;
            col++;
            token = strtok(NULL, ",");
        }
        row++;
    }
    free(line);
    fclose(f);
    return row;
}
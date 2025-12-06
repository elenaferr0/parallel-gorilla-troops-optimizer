#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <errno.h>
#include "gto/init.h"
#include "utils/probability_utils.h"

#include <time.h>
#include "utils/timer.h"

// Function to initialize the population
// X: pre-allocated population matrix (pop_size x variables_no)
void initialization(double *X, const int pop_size, const int variables_no, const double ub, const double lb,
                    const char *dataset_path) {
    // Per request: throw an error if the file is not provided
    if (dataset_path == NULL || dataset_path[0] == '\0') {
        fprintf(stderr, "Error: dataset CSV path not provided. Pass a valid path as the dataset_path parameter.\n");
        exit(EXIT_FAILURE);
    }

    log_stage_time("before dataset read");
    const int rows_read = read_dataset_csv(dataset_path, X, pop_size, variables_no);
    log_stage_time("after dataset read");

    if (rows_read < 0) {
        fprintf(stderr, "Error: could not open or read dataset CSV '%s': %s\n", dataset_path, strerror(errno));
        exit(EXIT_FAILURE);
    }

    // If file had fewer rows than pop_size, fill the rest randomly
    for (int i = rows_read; i < pop_size; i++) {
        for (int j = 0; j < variables_no; j++) {
            const int index = i * variables_no + j;
            X[index] = unif_0_1() * (ub - lb) + lb;
        }
    }
}

// Helper: read CSV file at `path` and populate X (row-major).
// Returns number of rows read on success (>=0), or -1 on error (file open/read error).
int read_dataset_csv(const char *path, double *X, const int pop_size, const int variables_no) {
    if (path == NULL || path[0] == '\0') {
        return -1;
    }

    FILE *f = fopen(path, "r");
    if (f == NULL) {
        return -1;
    }

    char *line = NULL;
    size_t len = 0;
    ssize_t read;
    int row = 0;
    while ((read = getline(&line, &len, f)) != -1 && row < pop_size) {
        // Remove trailing newline characters
        while (read > 0 && (line[read - 1] == '\n' || line[read - 1] == '\r')) {
            line[--read] = '\0';
        }

        // Parse comma-separated tokens
        char *token = strtok(line, ",");
        int col = 0;
        while (token != NULL && col < variables_no) {
            char *endptr = NULL;
            double v = strtod(token, &endptr);
            // Assign parsed value; per instructions no extra validation
            X[row * variables_no + col] = v;
            col++;
            token = strtok(NULL, ",");
        }
        row++;
    }

    free(line);
    fclose(f);
    return row; // number of rows read
}
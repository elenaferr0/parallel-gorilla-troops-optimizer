#include <stdio.h>
#include <stdlib.h>
#include "utils/convergence_curve.h"
#include <math.h>
#include <unistd.h>
#include <string.h>

void // write_convergence_csv(const int rank, const int *iterations, const double *values, const int num_points,
                           const char *output_dir) {
    if (values == NULL || iterations == NULL) {
        fprintf(stderr, "Rank %d: convergence data is NULL, not writing CSV\n", rank);
        return;
    }

    char filename[1024];
    const char *outdir = output_dir;
    if (outdir == NULL || outdir[0] == '\0') {
        fprintf(stderr, "Rank %d: output_dir is NULL or empty\n", rank);
        return;
    }

    snprintf(filename, sizeof(filename), "%s/convergence_rank%d.csv", outdir, rank);
    FILE *f = fopen(filename, "w");
    if (f == NULL) {
        fprintf(stderr, "Rank %d: Failed to open %s for writing\n", rank, filename);
        return;
    }

    // Header and rows
    fprintf(f, "iteration,value\n");
    for (int i = 0; i < num_points; i++) {
        fprintf(f, "%d,%.17g\n", iterations[i], values[i]);
    }
    fclose(f);
}
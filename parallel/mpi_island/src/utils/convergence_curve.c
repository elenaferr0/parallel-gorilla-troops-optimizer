#include <stdio.h>
#include <stdlib.h>
#include "utils/convergence_curve.h"

#include <unistd.h>
#include <string.h>

void write_convergence_csv(const int rank, const double *convergence_curve, const int max_iter, const char *output_dir) {
    if (convergence_curve == NULL) {
        fprintf(stderr, "Rank %d: convergence_curve is NULL, not writing CSV\n", rank);
        return;
    }

    char filename[1024];
    const char *outdir = output_dir;
    if (outdir == NULL || outdir[0] == '\0') {
        fprintf(stderr, "Rank %d: output_dir is NULL or empty\n", rank);
        return;
    }
    snprintf(filename, sizeof(filename), "%s/convergence_curve_rank%d.csv", outdir, rank);

    FILE *f = fopen(filename, "w");
    if (f == NULL) {
        fprintf(stderr, "Rank %d: Failed to open %s for writing\n", rank, filename);
        return;
    }

    // Header and rows
    fprintf(f, "iteration,value\n");
    for (int it = 0; it < max_iter; it++) {
        fprintf(f, "%d,%lf\n", it, convergence_curve[it]);
    }
    fclose(f);
}

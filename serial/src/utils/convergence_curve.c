#include <stdio.h>
#include <stdlib.h>
#include "utils/convergence_curve.h"

#include <unistd.h>
#include <string.h>

void write_convergence_csv(const double *convergence_curve, const int max_iter, const char *output_dir) {
    if (convergence_curve == NULL) {
        fprintf(stderr, "convergence_curve is NULL, not writing CSV\n");
        return;
    }

    char filename[1024];
    const char *outdir = output_dir;
    if (outdir == NULL || outdir[0] == '\0') {
        fprintf(stderr, "output_dir is NULL or empty\n");
        return;
    }

    // Ensure directory may exist; best-effort – caller should create it, but ensure file open doesn't fail silently
    snprintf(filename, sizeof(filename), "%s/convergence_curve.csv", outdir);

    FILE *f = fopen(filename, "w");
    if (f == NULL) {
        fprintf(stderr, "Failed to open %s for writing\n", filename);
        return;
    }

    // Header and rows
    fprintf(f, "iteration,value\n");
    for (int it = 0; it < max_iter; it++) {
        fprintf(f, "%d,%lf\n", it, convergence_curve[it]);
    }
    fclose(f);
}

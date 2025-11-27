#include <stdio.h>
#include <stdlib.h>
#include "utils/convergence_curve.h"

#include <unistd.h>

void write_convergence_csv(const int rank, const double *convergence_curve, const int max_iter) {
    if (convergence_curve == NULL) {
        fprintf(stderr, "Rank %d: convergence_curve is NULL, not writing CSV\n", rank);
        return;
    }

    char filename[512];
    const char* cwd[512];
    getcwd(cwd, sizeof(cwd));
    snprintf(filename, sizeof(filename), "%s/output/convergence_curve.csv", (char*)cwd);

    snprintf(filename, sizeof(filename), "%s/convergence_rank%d.csv", outdir, rank);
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

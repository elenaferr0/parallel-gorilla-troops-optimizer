#include <stdio.h>
#include <stdlib.h>
#include "utils/convergence_curve.h"
#include <math.h>
#include <unistd.h>

void write_convergence_csv(const int rank, const double *convergence_curve, const int max_iter) {
    if (convergence_curve == NULL) {
        fprintf(stderr, "Rank %d: convergence_curve is NULL, not writing CSV\n", rank);
        return;
    }

    char filename[512];
    const char* cwd[512];
    getcwd(cwd, sizeof(cwd));

    snprintf(filename, sizeof(filename), "%s/output/convergence_rank%d.csv", (char*)cwd, rank);
    FILE *f = fopen(filename, "w");
    if (f == NULL) {
        fprintf(stderr, "Rank %d: Failed to open %s for writing\n", rank, filename);
        return;
    }

    // Header and rows
    fprintf(f, "iteration,value\n");

    // Find last finite entry to avoid writing long tails of NaN
    int last_finite = -1;
    for (int it = 0; it < max_iter; it++) {
        if (isfinite(convergence_curve[it])) {
            last_finite = it;
        }
    }

    if (last_finite < 0) {
        // Nothing to write other than header
        fclose(f);
        return;
    }

    // Write iterations from 1..last_finite+1 using 1-based iteration numbering
    for (int it = 0; it <= last_finite; it++) {
        double v = convergence_curve[it];
        if (isfinite(v)) {
            fprintf(f, "%d,%.17g\n", it + 1, v);
        } else {
            fprintf(f, "%d,NaN\n", it + 1);
        }
    }
    fclose(f);
}

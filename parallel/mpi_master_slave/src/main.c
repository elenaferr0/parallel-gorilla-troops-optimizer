#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <time.h>
#include <math.h>
#include <string.h>

#include "../include/gto/data/evolution_params.h"
#include "utils/convergence_curve.h"
#include "mpi.h"
#include "gto/master.h"
#include "gto/slave.h"

void validate_args(int argc, char **argv,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound,
                   int *logging_freq);

int main(int argc, char **argv) {
    int size, rank;

    MPI_CHECKED(MPI_Init(&argc, &argv));
    MPI_CHECKED(MPI_Comm_size(MPI_COMM_WORLD, &size));
    MPI_CHECKED(MPI_Comm_rank(MPI_COMM_WORLD, &rank));

    // Seed with a constant
    srand((unsigned int) time(NULL) ^ (unsigned int) rank);

    const int variables_no_default = 100;

    // Initialize parameters struct without relying on defaults; rank 0 will populate from args
    EvolutionParams params;

    if (rank == 0) {
        // Require args: dataset_path num_vars global_population_size max_iter lower_bound upper_bound logging_freq
        if (argc < 8) {
            fprintf(stderr, "Usage: %s dataset_path num_vars global_population_size max_iter lower_bound upper_bound logging_freq\n", argv[0]);
            MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }

        const char *dataset_path = argv[1];
        if (dataset_path == NULL || dataset_path[0] == '\0') {
            fprintf(stderr, "Error: dataset_path is empty\n");
            MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }

        char *endptr = NULL;
        long nv = strtol(argv[2], &endptr, 10);
        if (endptr == argv[2] || nv <= 0) { fprintf(stderr, "Error: invalid num_vars '%s'\n", argv[2]); MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1)); }
        params.num_vars = (int) nv;

        long gp = strtol(argv[3], &endptr, 10);
        if (endptr == argv[3] || gp <= 0) {
            fprintf(stderr, "Error: invalid global_population_size '%s'\n", argv[3]);
            MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.global_population_size = (int) gp;

        endptr = NULL;
        long mi = strtol(argv[4], &endptr, 10);
        if (endptr == argv[4] || mi <= 0) {
            fprintf(stderr, "Error: invalid max_iter '%s'\n", argv[4]);
            MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.max_iter = (int) mi;

        endptr = NULL;
        double lb = strtod(argv[5], &endptr);
        if (endptr == argv[5]) {
            fprintf(stderr, "Error: invalid lower_bound '%s'\n", argv[5]);
            MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.lower_bound = lb;

        endptr = NULL;
        double ub = strtod(argv[6], &endptr);
        if (endptr == argv[6]) {
            fprintf(stderr, "Error: invalid upper_bound '%s'\n", argv[6]);
            MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.upper_bound = ub;

        endptr = NULL;
        long lf = strtol(argv[7], &endptr, 10);
        if (endptr == argv[7] || lf <= 0) {
            fprintf(stderr, "Error: invalid logging_freq '%s'\n", argv[7]);
            MPI_CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.logging_freq = (int) lf;

        // Copy dataset path into params.dataset_path (fixed size 256)
        strncpy(params.dataset_path, dataset_path, sizeof(params.dataset_path));
        params.dataset_path[sizeof(params.dataset_path)-1] = '\0';

        if (params.lower_bound >= params.upper_bound) {
            fprintf(stderr, "Warning: lower_bound >= upper_bound (%f >= %f). Swapping values.\n", params.lower_bound,
                    params.upper_bound);
            const double t = params.lower_bound;
            params.lower_bound = params.upper_bound;
            params.upper_bound = t;
        }

        if (params.global_population_size < size - 1) {
            fprintf(
                stderr,
                "Warning: global_population_size (%d) < number of ranks (%d). Increasing global_population_size to %d.\n",
                params.global_population_size, size - 1, size - 1);
            params.global_population_size = size - 1;
        }

        strncpy(params.output_dir, "./", sizeof(params.output_dir));
        params.output_dir[sizeof(params.output_dir)-1] = '\0';
    }

    // Provide a default for other ranks before broadcast
    if (rank != 0) params.num_vars = variables_no_default;

    // Create custom MPI datatype and broadcast all parameters at once
    MPI_Datatype mpi_params_type;
    create_evolution_params_datatype(&mpi_params_type);
    MPI_CHECKED(MPI_Bcast(&params, 1, mpi_params_type, 0, MPI_COMM_WORLD));
    MPI_CHECKED(MPI_Type_free(&mpi_params_type));

    const int variables_no = params.num_vars;

    // Results allocation
    double silverback_score;
    double *silverback = malloc(variables_no * sizeof(double));
    if (!silverback) {
        fprintf(stderr, "Allocation failed\n");
        MPI_CHECKED(MPI_Finalize());
        return 1;
    }
    // Initialize silverback to NaN so partial runs or ranks that never update are explicit
    for (int i = 0; i < variables_no; i++) {
        silverback[i] = NAN;
    }
    double *convergence_curve = malloc(params.max_iter * sizeof(double));
    if (!convergence_curve) {
        free(silverback);
        fprintf(stderr, "Allocation failed\n");
        MPI_CHECKED(MPI_Finalize());
        return 1;
    }
    // Initialize convergence curve with NaN sentinel values
    for (int i = 0; i < params.max_iter; i++) {
        convergence_curve[i] = NAN;
    }

    // Call the appropriate GTO entrypoint depending on the role (master/slave)
    if (rank == 0) {
        GTO_master(&params, silverback, &silverback_score, convergence_curve, variables_no);
    } else {
        GTO_slave(&params, variables_no, rank, size, convergence_curve, silverback, &silverback_score);
    }

    // Each process writes its own convergence curve to a CSV file: convergence_rank<rank>.csv
    write_convergence_csv(rank, convergence_curve, params.max_iter, params.output_dir);

    if (rank == 0) {
        printf("Final Silverback Score: %lf\n", silverback_score);
        printf("Best estimated Silverback position: ");
        for (int i = 0; i < variables_no; i++) {
            printf("%lf ", silverback[i]);
        }
        printf("\n");
    }

    // Cleanup
    free(silverback);
    free(convergence_curve);

    MPI_CHECKED(MPI_Finalize());
    return 0;
}

void validate_args(int argc, char **argv,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound,
                   int *logging_freq) {
    if (argc >= 2) {
        char *endptr = NULL;
        const long v = strtol(argv[1], &endptr, 10);
        if (endptr != argv[1] && v > 0) {
            *global_population_size = (int) v;
        } else {
            fprintf(stderr, "Warning: invalid global_population_size '%s', using default %d\n", argv[1], *global_population_size);
        }
    }
    if (argc >= 3) {
        char *endptr = NULL;
        const long v = strtol(argv[2], &endptr, 10);
        if (endptr != argv[2] && v > 0) {
            *max_iter = (int) v;
        } else {
            fprintf(stderr, "Warning: invalid max_iter '%s', using default %d\n", argv[2], *max_iter);
        }
    }
    if (argc >= 4) {
        char *endptr = NULL;
        const double d = strtod(argv[3], &endptr);
        if (endptr != argv[3]) {
            *lower_bound = d;
        } else {
            fprintf(stderr, "Warning: invalid lower_bound '%s', using default %f\n", argv[3], *lower_bound);
        }
    }
    if (argc >= 5) {
        char *endptr = NULL;
        const double d = strtod(argv[4], &endptr);
        if (endptr != argv[4]) {
            *upper_bound = d;
        } else {
            fprintf(stderr, "Warning: invalid upper_bound '%s', using default %f\n", argv[4], *upper_bound);
        }
    }

    if (argc >= 6) {
        char *endptr = NULL;
        const long v = strtol(argv[5], &endptr, 10);
        if (endptr != argv[5] && v > 0) {
            *logging_freq = (int) v;
        } else {
            fprintf(stderr, "Warning: invalid logging_freq '%s', using default %d\n", argv[5], *logging_freq);
        }
    }
}

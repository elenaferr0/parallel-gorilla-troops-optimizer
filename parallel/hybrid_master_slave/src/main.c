#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <time.h>
#include <math.h>
#include <omp.h>
#include <string.h>

#include "../include/gto/data/evolution_params.h"
#include "mpi.h"
#include "gto/master.h"
#include "gto/slave.h"
#include "utils/mpi_checked.h"

void validate_args(int argc, char **argv,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound);

int main(int argc, char **argv) {
    int size, rank;
    int provided;

    CHECKED(MPI_Init_thread(&argc, &argv, MPI_THREAD_FUNNELED, &provided));
    if (provided < MPI_THREAD_FUNNELED) {
        fprintf(stderr, "MPI_THREAD_FUNNELED not supported\n");
        MPI_Abort(MPI_COMM_WORLD, 1);
    }
    CHECKED(MPI_Comm_size(MPI_COMM_WORLD, &size));
    CHECKED(MPI_Comm_rank(MPI_COMM_WORLD, &rank));

    double exec_timings[3];

    CHECKED(MPI_Barrier(MPI_COMM_WORLD));
    exec_timings[0] = MPI_Wtime();

    // Seed with a constant
    srand((unsigned int) time(NULL) ^ (unsigned int) rank);

    const int variables_no_default = 100;

    EvolutionParams params;

    if (rank == 0) {
        // Require args: dataset_path num_vars global_population_size max_iter lower_bound upper_bound [output_dir]
        if (argc < 7) {
            fprintf(stderr, "Usage: %s dataset_path num_vars global_population_size max_iter lower_bound upper_bound [output_dir]\n",
                    argv[0]);
            CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }

        const char *dataset_path = argv[1];
        if (dataset_path == NULL || dataset_path[0] == '\0') {
            fprintf(stderr, "Error: dataset_path is empty\n");
            CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }

        // Copy dataset path into params so it will be available on all ranks after the broadcast
        strncpy(params.dataset_path, dataset_path, sizeof(params.dataset_path));
        params.dataset_path[sizeof(params.dataset_path) - 1] = '\0';

        char *endptr = NULL;
        long nv = strtol(argv[2], &endptr, 10);
        if (endptr == argv[2] || nv <= 0) {
            fprintf(stderr, "Error: invalid num_vars '%s'\n", argv[2]);
            CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.num_vars = (int) nv;

        long gp = strtol(argv[3], &endptr, 10);
        if (endptr == argv[3] || gp <= 0) {
            fprintf(stderr, "Error: invalid global_population_size '%s'\n", argv[3]);
            CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.global_population_size = (int) gp;

        endptr = NULL;
        long mi = strtol(argv[4], &endptr, 10);
        if (endptr == argv[4] || mi <= 0) {
            fprintf(stderr, "Error: invalid max_iter '%s'\n", argv[4]);
            CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.max_iter = (int) mi;

        endptr = NULL;
        double lb = strtod(argv[5], &endptr);
        if (endptr == argv[5]) {
            fprintf(stderr, "Error: invalid lower_bound '%s'\n", argv[5]);
            CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.lower_bound = lb;

        endptr = NULL;
        double ub = strtod(argv[6], &endptr);
        if (endptr == argv[6]) {
            fprintf(stderr, "Error: invalid upper_bound '%s'\n", argv[6]);
            CHECKED(MPI_Abort(MPI_COMM_WORLD, 1));
        }
        params.upper_bound = ub;

        // Optional output directory argument (argv[7])
        if (argc >= 8 && argv[7] != NULL && argv[7][0] != '\0') {
            strncpy(params.output_dir, argv[7], sizeof(params.output_dir));
            params.output_dir[sizeof(params.output_dir) - 1] = '\0';
        } else {
            strncpy(params.output_dir, "./", sizeof(params.output_dir));
            params.output_dir[sizeof(params.output_dir) - 1] = '\0';
        }
    }

    // Provide a default for other ranks before broadcast
    if (rank != 0) params.num_vars = variables_no_default;


    #ifdef _OPENMP
        int n_threads = omp_get_num_threads();
    #else
        int n_threads = 1;
    #endif

    // Create custom MPI datatype and broadcast all parameters at once
    MPI_Datatype mpi_params_type;
    create_evolution_params_datatype(&mpi_params_type);
    CHECKED(MPI_Bcast(&params, 1, mpi_params_type, 0, MPI_COMM_WORLD));
    CHECKED(MPI_Type_free(&mpi_params_type));

    // print all params
    // printf("[%d] Evolution Parameters:\n", rank);
    // printf("  dataset_path: %s\n", params.dataset_path);
    // printf("  num_vars: %d\n", params.num_vars);
    // printf("  global_population_size: %d\n", params.global_population_size);
    // printf("  max_iter: %d\n", params.max_iter);
    // printf("  lower_bound: %f\n", params.lower_bound);
    // printf("  upper_bound: %f\n", params.upper_bound);
    // printf("  output_dir: %s\n", params.output_dir);

    printf("N. threads %d\n", n_threads);
    printf("MPI Size %d\n", size);

    const int variables_no = params.num_vars;

    // Results allocation
    double silverback_score;
    double *silverback = malloc(variables_no * sizeof(double));
    if (!silverback) {
        fprintf(stderr, "Allocation failed\n");
        CHECKED(MPI_Finalize());
        return 1;
    }
    // Initialize silverback to NaN so partial runs or ranks that never update are explicit
    for (int i = 0; i < variables_no; i++) {
        silverback[i] = NAN;
    }
    int step = params.max_iter / 100;
    if (step == 0) step = 1;
    int conv_size = (params.max_iter + step - 1) / step;
    int *convergence_iterations = malloc(conv_size * sizeof(int));
    double *convergence_values = malloc(conv_size * sizeof(double));
    if (!convergence_iterations || !convergence_values) {
        free(silverback);
        fprintf(stderr, "Allocation failed\n");
        CHECKED(MPI_Finalize());
        return 1;
    }
    // Initialize convergence curve with NaN sentinel values
    for (int i = 0; i < conv_size; i++) {
        convergence_iterations[i] = NAN;
        convergence_values[i] = NAN;
    }

    // Call the appropriate GTO entrypoint depending on the role (master/slave)
    int num_stored;
    if (rank == 0) {
        GTO_master(&params, silverback, &silverback_score, convergence_iterations, convergence_values, &num_stored,
                   variables_no, exec_timings, n_threads);
    } else {
        GTO_slave(&params, variables_no, rank, size, convergence_iterations, convergence_values, &num_stored,
                  silverback, &silverback_score, n_threads);
    }

    CHECKED(MPI_Barrier(MPI_COMM_WORLD));
    exec_timings[2] = MPI_Wtime();

    // Each process writes its own convergence curve to a CSV file: convergence_rank<rank>.csv
    // write_convergence_csv(rank, convergence_iterations, convergence_values, num_stored, params.output_dir);

    // Write exec_timings to a log file
    {
        const double total_time = exec_timings[2] - exec_timings[0];
        const double computation_time = exec_timings[2] - exec_timings[1];

        char filename[1024];
        snprintf(filename, sizeof(filename), "%s/exec_timings_rank_%d.log", params.output_dir, rank);
        FILE *fp = fopen(filename, "w");
        if (fp) {
            fprintf(fp, "total_time: %.10f\n", total_time);
            fprintf(fp, "computation_time: %.10f\n", computation_time);

            fclose(fp);
        } else {
            fprintf(stderr, "Failed to open %s for writing\n", filename);
        }
    }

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
    free(convergence_iterations);
    free(convergence_values);

    CHECKED(MPI_Finalize());
    return 0;
}

void validate_args(int argc, char **argv,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound) {
    if (argc >= 2) {
        char *endptr = NULL;
        const long v = strtol(argv[1], &endptr, 10);
        if (endptr != argv[1] && v > 0) {
            *global_population_size = (int) v;
        } else {
            fprintf(stderr, "Warning: invalid global_population_size '%s', using default %d\n", argv[1],
                    *global_population_size);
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
}
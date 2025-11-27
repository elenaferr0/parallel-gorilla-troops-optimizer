#include <stdio.h>
#include <stdlib.h>
#include <stddef.h>
#include <time.h>
#include <string.h>

#include "gto/gorilla_troops_optimizer.h"
#include "gto/evolution_params.h"
#include "utils/convergence_curve.h"
#include "mpi.h"

void validate_args(int argc, char **argv,
                   int mpi_size,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound,
                   int *migration_freq,
                   int *logging_freq,
                   MigrationTopology *topology);

void create_evolution_params_datatype(MPI_Datatype *out);


int main(int argc, char **argv) {
    int size, rank;

    MPI_Init(&argc, &argv);
    MPI_Comm_size(MPI_COMM_WORLD, &size);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);

    // Seed the random number generator (include rank to diversify seeds across processes)
    srand((unsigned int) time(NULL) ^ (unsigned int) rank);

    //// Configurable via command line args (positional):
    ////   argv[1] = dataset_path
    ////   argv[2] = num_vars (int)
    ////   argv[3] = global_population_size (int)
    ////   argv[4] = max_iter (int)
    ////   argv[5] = lower_bound (double)
    ////   argv[6] = upper_bound (double)
    ////   argv[7] = migration_freq (int)
    ////   argv[8] = topology (int: 0 for RING, 1 for ALL_TO_ALL)

    EvolutionParams params;

    if (rank == 0) {
        // Require args: dataset_path num_vars global_population_size max_iter lower_bound upper_bound migration_freq topology [logging_freq]
        if (argc < 9) {
            fprintf(stderr, "Usage: %s dataset_path num_vars global_population_size max_iter lower_bound upper_bound migration_freq topology [logging_freq]\n", argv[0]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }

        const char* dataset_path = argv[1];
        if (dataset_path == NULL || dataset_path[0] == '\0') { fprintf(stderr, "Error: dataset_path is empty\n"); MPI_Abort(MPI_COMM_WORLD, 1); }

        char *endptr = NULL;
        long nv = strtol(argv[2], &endptr, 10);
        if (endptr == argv[2] || nv <= 0) { fprintf(stderr, "Error: invalid num_vars '%s'\n", argv[2]); MPI_Abort(MPI_COMM_WORLD, 1); }
        params.num_vars = (int) nv;

        long gp = strtol(argv[3], &endptr, 10);
        if (endptr == argv[3] || gp <= 0) { fprintf(stderr, "Error: invalid global_population_size '%s'\n", argv[3]); MPI_Abort(MPI_COMM_WORLD, 1); }
        params.global_population_size = (int) gp;

        endptr = NULL;
        long mi = strtol(argv[4], &endptr, 10);
        if (endptr == argv[4] || mi <= 0) { fprintf(stderr, "Error: invalid max_iter '%s'\n", argv[4]); MPI_Abort(MPI_COMM_WORLD, 1); }
        params.max_iter = (int) mi;

        endptr = NULL;
        double lb = strtod(argv[5], &endptr);
        if (endptr == argv[5]) { fprintf(stderr, "Error: invalid lower_bound '%s'\n", argv[5]); MPI_Abort(MPI_COMM_WORLD, 1); }
        params.lower_bound = lb;

        endptr = NULL;
        double ub = strtod(argv[6], &endptr);
        if (endptr == argv[6]) { fprintf(stderr, "Error: invalid upper_bound '%s'\n", argv[6]); MPI_Abort(MPI_COMM_WORLD, 1); }
        params.upper_bound = ub;

        endptr = NULL;
        long mf = strtol(argv[7], &endptr, 10);
        if (endptr == argv[7] || mf <= 0) { fprintf(stderr, "Error: invalid migration_freq '%s'\n", argv[7]); MPI_Abort(MPI_COMM_WORLD, 1); }
        params.migration_freq = (int) mf;

        endptr = NULL;
        long topo = strtol(argv[8], &endptr, 10);
        if (endptr == argv[8] || (topo != 0 && topo != 1)) { fprintf(stderr, "Error: invalid topology '%s'\n", argv[8]); MPI_Abort(MPI_COMM_WORLD, 1); }
        params.topology = (MigrationTopology) topo;

        // Optional logging_freq
        if (argc >= 10) {
            endptr = NULL;
            long lf = strtol(argv[9], &endptr, 10);
            if (endptr == argv[9] || lf <= 0) { fprintf(stderr, "Error: invalid logging_freq '%s'\n", argv[9]); MPI_Abort(MPI_COMM_WORLD, 1); }
            params.logging_freq = (int) lf;
        } else {
            params.logging_freq = params.migration_freq;
        }

        // Copy dataset path into params.dataset_path
        strncpy(params.dataset_path, dataset_path, sizeof(params.dataset_path));
        params.dataset_path[sizeof(params.dataset_path)-1] = '\0';

        // Optional output_dir: if provided as extra arg (argv[10] when logging_freq provided) or via env OUTPUT_DIR
        const char *outdir = NULL;
        if (argc >= 11) {
            outdir = argv[10];
        } else if (argc >= 10) {
            if (strchr(argv[9], '/') != NULL) outdir = argv[9];
            else outdir = getenv("OUTPUT_DIR");
        } else {
            outdir = getenv("OUTPUT_DIR");
        }
        if (outdir == NULL || outdir[0] == '\0') outdir = "./output";
        strncpy(params.output_dir, outdir, sizeof(params.output_dir));
        params.output_dir[sizeof(params.output_dir)-1] = '\0';

        if (params.lower_bound >= params.upper_bound) {
            fprintf(stderr, "Warning: lower_bound >= upper_bound (%f >= %f). Swapping values.\n", params.lower_bound,
                    params.upper_bound);
            const double t = params.lower_bound;
            params.lower_bound = params.upper_bound;
            params.upper_bound = t;
        }

        if (params.global_population_size < size) {
            fprintf(
                stderr,
                "Warning: global_population_size (%d) < number of ranks (%d). Increasing global_population_size to %d.\n",
                params.global_population_size, size, size);
            params.global_population_size = size;
        }
    }

    // Provide default for non-root ranks
    if (rank != 0) params.num_vars = 100;

    // Create custom MPI datatype and broadcast all parameters at once
    MPI_Datatype mpi_params_type;
    create_evolution_params_datatype(&mpi_params_type);
    MPI_Bcast(&params, 1, mpi_params_type, 0, MPI_COMM_WORLD);
    MPI_Type_free(&mpi_params_type);

    const int variables_no = params.num_vars;

    // Distribute the global population across ranks fairly: some ranks get one extra individual when not divisible
    const int base = params.global_population_size / size;
    const int rem = params.global_population_size % size;
    const int local_population_size = base + (rank < rem ? 1 : 0);

    printf("Process %d of %d: Local population size = %d\n", rank, size, local_population_size);

    // Results allocation
    double local_silverback_score;
    double *local_silverback = malloc(variables_no * sizeof(double));
    if (!local_silverback) {
        fprintf(stderr, "Allocation failed\n");
        MPI_Finalize();
        return 1;
    }
    double *convergence_curve = malloc(params.max_iter * sizeof(double));
    if (!convergence_curve) {
        free(local_silverback);
        fprintf(stderr, "Allocation failed\n");
        MPI_Finalize();
        return 1;
    }

    // Start timer and run the heavy computation
    GTO(local_population_size, &params, variables_no,
        &local_silverback_score, local_silverback, convergence_curve, size, rank);

    // Find the global best silverback across all processes. To minimize communication,
    // MPI_Allreduce computes the minimum score and the rank of the process that has it.
    struct {
        double score;
        int rank;
    } local_data, global_data;

    local_data.score = local_silverback_score;
    local_data.rank = rank;

    MPI_Allreduce(&local_data, &global_data, 1, MPI_DOUBLE_INT, MPI_MINLOC, MPI_COMM_WORLD);

    // If this process is the best, send its solution to rank 0 (unless it's already rank 0)
    if (rank == global_data.rank) {
        printf("Process %d has the best Silverback Score: %lf\n", rank, local_silverback_score);
        if (rank != 0) {
            MPI_Send(local_silverback, variables_no, MPI_DOUBLE, 0, 0, MPI_COMM_WORLD);
        }
    } else if (rank == 0) {
        // Receive variables from the best process, override process 0's local_silverback
        MPI_Recv(local_silverback, variables_no, MPI_DOUBLE, global_data.rank, 0, MPI_COMM_WORLD, MPI_STATUS_IGNORE);
    }

    // Each process writes its own convergence curve to a CSV file: convergence_rank<rank>.csv
    write_convergence_csv(rank, convergence_curve, params.max_iter, params.output_dir);

    printf("Final Silverback Score: %lf\n", global_data.score);
    printf("Best estimated Silverback position: ");
    for (int i = 0; i < variables_no; i++) {
        printf("%lf ", local_silverback[i]);
    }
    printf("\n");

    // Cleanup
    free(local_silverback);
    free(convergence_curve);

    MPI_Finalize();
    return 0;
}

void validate_args(const int argc, char **argv,
                    int mpi_size,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound,
                   int *migration_freq,
                   int *logging_freq,
                   MigrationTopology *topology) {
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
            *migration_freq = (int) v;
            *logging_freq = (int) v; // Set logging_freq to migration_freq for consistency
        } else {
            fprintf(stderr, "Warning: invalid migration_freq '%s', using default %d\n", argv[5], *migration_freq);
        }
    }
    if (argc >= 7) {
        char *endptr = NULL;
        const long v = strtol(argv[6], &endptr, 10);
        // assert that if topology = HyperCube then size is a power of 2
        if (v == 1) {
            const int is_power_of_two = (mpi_size & (mpi_size - 1)) == 0;
            if (!is_power_of_two) {
                fprintf(stderr, "Warning: HyperCube topology requires number of processes to be a power of 2. Using default topology %d\n", *topology);
                return;
            }
        }

        if (endptr != argv[6] && (v == 0 || v == 1)) {
            *topology = (int) v;
        } else {
            fprintf(stderr, "Warning: invalid topology '%s', using default %d\n", argv[6], *topology);
        }
    }

}

void create_evolution_params_datatype(MPI_Datatype *out) {
    const int block_lengths[] = {1, 1, 1, 1, 1, 1, 1, 1, 256, 256};
    const MPI_Aint offsets[] = {
        offsetof(EvolutionParams, global_population_size),
        offsetof(EvolutionParams, max_iter),
        offsetof(EvolutionParams, num_vars),
        offsetof(EvolutionParams, lower_bound),
        offsetof(EvolutionParams, upper_bound),
        offsetof(EvolutionParams, migration_freq),
        offsetof(EvolutionParams, logging_freq),
        offsetof(EvolutionParams, topology),
        offsetof(EvolutionParams, dataset_path),
        offsetof(EvolutionParams, output_dir)
    };
    const MPI_Datatype types[] = {MPI_INT, MPI_INT, MPI_INT, MPI_DOUBLE, MPI_DOUBLE, MPI_INT, MPI_INT, MPI_INT, MPI_CHAR, MPI_CHAR};

    MPI_Type_create_struct(10, block_lengths, offsets, types, out);
    MPI_Type_commit(out);
}

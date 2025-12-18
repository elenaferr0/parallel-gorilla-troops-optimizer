#include <stdio.h>
#include <stdlib.h>
#include <stddef.h>
#include <time.h>
#include <string.h>
#include <omp.h>

#include "gto/gorilla_troops_optimizer.h"
#include "gto/evolution_params.h"
#include "mpi.h"
#include "utils/mpi_checked.h"

void validate_args(int argc, char **argv,
                   int mpi_size,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound,
                   int *migration_freq,
                   MigrationTopology *topology);

void create_evolution_params_datatype(MPI_Datatype * out);


int main(int argc, char **argv) {
    int size, rank;
    int provided;

    MPI_CHECKED(MPI_Init_thread(&argc, &argv, MPI_THREAD_FUNNELED, &provided));
    if (provided < MPI_THREAD_FUNNELED) {
        fprintf(stderr, "MPI_THREAD_FUNNELED not supported\n");
        MPI_Abort(MPI_COMM_WORLD, 1);
    }
    MPI_CHECKED(MPI_Comm_size(MPI_COMM_WORLD, &size));
    MPI_CHECKED(MPI_Comm_rank(MPI_COMM_WORLD, &rank));

    double exec_timings[3];

    MPI_CHECKED(MPI_Barrier(MPI_COMM_WORLD));
    exec_timings[0] = MPI_Wtime();

    // Seed the random number generator (include rank to diversify seeds across processes)
    srand((unsigned int) time(NULL) ^ (unsigned int) rank);

    // Initialize parameters struct without relying on defaults; rank 0 will populate from args
    EvolutionParams params = {0};

    // read and print no of omp threads

    #ifdef _OPENMP
        int n_threads = omp_get_num_threads();
    #else
        int n_threads = 1;
    #endif
    printf("MPI Process %d of %d: OpenMP max threads = %d\n", rank, size, n_threads);

    if (rank == 0) {
        if (argc < 9) {
            fprintf(
                stderr,
                "Usage: %s dataset_path num_vars global_population_size lower_bound upper_bound max_iter migration_freq topology output_dir\n",
                argv[0]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }

        const char *dataset_path = argv[1];
        if (dataset_path == NULL || dataset_path[0] == '\0') {
            fprintf(stderr, "Error: dataset_path is empty\n");
            MPI_Abort(MPI_COMM_WORLD, 1);
        }

        char *endptr = NULL;
        const long nv = strtol(argv[2], &endptr, 10);
        if (endptr == argv[2] || nv <= 0) {
            fprintf(stderr, "Error: invalid num_vars '%s'\n", argv[2]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        params.num_vars = (int) nv;

        const long gp = strtol(argv[3], &endptr, 10);
        if (endptr == argv[3] || gp <= 0) {
            fprintf(stderr, "Error: invalid global_population_size '%s'\n", argv[3]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        params.global_population_size = (int) gp;

        endptr = NULL;
        const double lb = strtod(argv[4], &endptr);
        if (endptr == argv[4]) {
            fprintf(stderr, "Error: invalid lower_bound '%s'\n", argv[4]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        params.lower_bound = lb;

        endptr = NULL;
        const double ub = strtod(argv[5], &endptr);
        if (endptr == argv[5]) {
            fprintf(stderr, "Error: invalid upper_bound '%s'\n", argv[5]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        params.upper_bound = ub;

        if (params.lower_bound >= params.upper_bound) {
            fprintf(stderr, "Warning: lower_bound >= upper_bound (%f >= %f). Swapping values.\n", params.lower_bound, params.upper_bound);
            const double t = params.lower_bound;
            params.lower_bound = params.upper_bound;
            params.upper_bound = t;
        }

        endptr = NULL;
        const long mi = strtol(argv[6], &endptr, 10);
        printf("argv[6] = '%s'\n", argv[6]);
        if (endptr == argv[6] || mi <= 0) {
            fprintf(stderr, "Error: invalid max_iter '%s'\n", argv[6]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        params.max_iter = (int) mi;

        endptr = NULL;
        const long mf = strtol(argv[7], &endptr, 10);
        if (endptr == argv[7] || mf <= 0) {
            fprintf(stderr, "Error: invalid migration_freq '%s'\n", argv[7]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        params.migration_freq = (int) mf;

        endptr = NULL;
        const long topo = strtol(argv[8], &endptr, 10);
        if (endptr == argv[8] || (topo != 0 && topo != 1)) {
            fprintf(stderr, "Error: invalid topology '%s'\n", argv[8]);
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        params.topology = (MigrationTopology) topo;

        // Copy dataset path into params.dataset_path
        strncpy(params.dataset_path, dataset_path, sizeof(params.dataset_path));
        params.dataset_path[sizeof(params.dataset_path) - 1] = '\0';

        // output_dir is argv[9] (required)
        const char *outdir = argv[9];
        if (outdir == NULL || outdir[0] == '\0') {
            fprintf(stderr, "Error: output_dir is empty\n");
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        strncpy(params.output_dir, outdir, sizeof(params.output_dir));
        params.output_dir[sizeof(params.output_dir) - 1] = '\0';
    }

    // Provide a safe default for num_vars in case older code doesn't set it
    if (rank != 0) {
        params.num_vars = 100; // will be overwritten by broadcast
    }

    // Create custom MPI datatype and broadcast all parameters at once
    MPI_Datatype mpi_params_type;
    create_evolution_params_datatype(&mpi_params_type);
    MPI_CHECKED(MPI_Bcast(&params, 1, mpi_params_type, 0, MPI_COMM_WORLD));
    MPI_CHECKED(MPI_Type_free(&mpi_params_type));


    // Distribute the global population across ranks fairly: some ranks get one extra individual when not divisible
    const int base = params.global_population_size / size;
    const int rem = params.global_population_size % size;
    const int local_population_size = base + (rank < rem ? 1 : 0);

    // Compute start_row for this rank's subpopulation
    int start_row = 0;
    for (int i = 0; i < rank; i++) {
        const int local_for_i = base + (i < rem ? 1 : 0);
        start_row += local_for_i;
    }
    params.start_row = start_row;

    // print all params:
    printf("Evolution Parameters:\n");
    printf("  Dataset Path: %s\n", params.dataset_path);
    printf("  Number of Variables: %d\n", params.num_vars);
    printf("  Global Population Size: %d\n", params.global_population_size);
    printf("  Max Iterations: %d\n", params.max_iter);
    printf("  Lower Bound: %f\n", params.lower_bound);
    printf("  Upper Bound: %f\n", params.upper_bound);
    printf("  Migration Frequency: %d\n", params.migration_freq);
    printf("  Topology: %s\n", params.topology == HYPERCUBE ? "HyperCube" : "Ring");
    printf("  Output Directory: %s\n", params.output_dir);

    // Print OpenMP configuration
    #pragma omp parallel default(none)
    {
        if (omp_get_thread_num() == 0) {
            printf("OpenMP Configuration:\n");
            printf("  Max threads available: %d\n", omp_get_max_threads());
            printf("  Threads in parallel region: %d\n", omp_get_num_threads());
        }
    }

    const int variables_no = params.num_vars;

    printf("Process %d of %d: Local population size = %d\n", rank, size, local_population_size);

    // Results allocation
    double local_silverback_score;
    double *local_silverback = malloc(variables_no * sizeof(double));
    if (!local_silverback) {
        fprintf(stderr, "Allocation failed\n");
        MPI_CHECKED(MPI_Finalize());
        return 1;
    }
    int step = params.max_iter / 100;
    if (step == 0) step = 1;
    const int conv_size = (params.max_iter + step - 1) / step;
    int *convergence_iterations = malloc(conv_size * sizeof(int));
    double *convergence_values = malloc(conv_size * sizeof(double));
    if (!convergence_iterations || !convergence_values) {
        free(local_silverback);
        fprintf(stderr, "Allocation failed\n");
        MPI_CHECKED(MPI_Finalize());
        return 1;
    }

    int num_stored;
    GTO(local_population_size, &params, variables_no,
        &local_silverback_score, local_silverback, convergence_iterations, convergence_values, &num_stored, size, rank, exec_timings, n_threads);

    // Find the global best silverback across all processes. To minimize communication,
    // MPI_Allreduce computes the minimum score and the rank of the process that has it.
    typedef struct {
        double score;
        int rank;
    } __attribute__((packed)
    )
    GlobalData;

    GlobalData local_data, global_data;

    local_data.score = local_silverback_score;
    local_data.rank = rank;

    MPI_CHECKED(MPI_Allreduce(&local_data, &global_data, 1, MPI_DOUBLE_INT, MPI_MINLOC, MPI_COMM_WORLD));

    // If this process is the best, send its solution to rank 0 (unless it's already rank 0)
    if (rank == global_data.rank) {
        printf("Process %d has the best Silverback Score: %lf\n", rank, local_silverback_score);
        if (rank != 0) {
            MPI_CHECKED(MPI_Send(local_silverback, variables_no, MPI_DOUBLE, 0, 0, MPI_COMM_WORLD));
        }
    } else if (rank == 0) {
        // Receive variables from the best process, override process 0's local_silverback
        if (global_data.rank != 0) {
            MPI_CHECKED(MPI_Recv(local_silverback, variables_no, MPI_DOUBLE, global_data.rank, 0, MPI_COMM_WORLD, MPI_STATUS_IGNORE));
            local_silverback_score = global_data.score;
        }
    }

    MPI_CHECKED(MPI_Barrier(MPI_COMM_WORLD));
    exec_timings[2] = MPI_Wtime();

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


    // Each process writes its own convergence curve to a CSV file: convergence_rank<rank>.csv
    // write_convergence_csv(rank, convergence_iterations, convergence_values, num_stored, params.output_dir);
    // log_stage_time("wrote convergence curve");

    printf("Final Silverback Score: %lf\n", global_data.score);
    printf("Best estimated Silverback position: ");
    for (int i = 0; i < variables_no; i++) {
        printf("%lf ", local_silverback[i]);
    }
    printf("\n");

    // Cleanup
    free(local_silverback);
    free(convergence_iterations);
    free(convergence_values);

    MPI_CHECKED(MPI_Finalize());
    return 0;
}

void validate_args(const int argc, char **argv,
                   int mpi_size,
                   int *global_population_size,
                   int *max_iter,
                   double *lower_bound,
                   double *upper_bound,
                   int *migration_freq,
                   MigrationTopology *topology) {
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

    if (argc >= 6) {
        char *endptr = NULL;
        const long v = strtol(argv[5], &endptr, 10);
        if (endptr != argv[5] && v > 0) {
            *migration_freq = (int) v;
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
                fprintf(
                    stderr,
                    "Warning: HyperCube topology requires number of processes to be a power of 2. Using default topology %d\n",
                    *topology);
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
    // Build MPI struct type using addresses (displacements) computed from a temporary EvolutionParams instance.

    const EvolutionParams tmp = {0};

    MPI_Aint base_addr;
    MPI_Aint addrs[10];

    MPI_Get_address(&tmp, &base_addr);
    MPI_Get_address(&tmp.global_population_size, &addrs[0]);
    MPI_Get_address(&tmp.max_iter, &addrs[1]);
    MPI_Get_address(&tmp.num_vars, &addrs[2]);
    MPI_Get_address(&tmp.lower_bound, &addrs[3]);
    MPI_Get_address(&tmp.upper_bound, &addrs[4]);
    MPI_Get_address(&tmp.migration_freq, &addrs[5]);
    MPI_Get_address(&tmp.topology, &addrs[6]);
    MPI_Get_address(&tmp.dataset_path, &addrs[7]);
    MPI_Get_address(&tmp.output_dir, &addrs[8]);
    MPI_Get_address(&tmp.start_row, &addrs[9]);

    // Compute displacements relative to base address
    MPI_Aint displs[10];
    for (int i = 0; i < 10; ++i) {
        displs[i] = addrs[i] - base_addr;
    }

    const int block_lengths[] = {1, 1, 1, 1, 1, 1, 1, (int) sizeof(tmp.dataset_path), (int) sizeof(tmp.output_dir), 1};
    const MPI_Datatype types[] = {
        MPI_INT, MPI_INT, MPI_INT, MPI_DOUBLE, MPI_DOUBLE, MPI_INT, MPI_INT, MPI_CHAR, MPI_CHAR, MPI_INT
    };

    MPI_Type_create_struct(10, block_lengths, displs, types, out);
    MPI_Type_commit(out);
}
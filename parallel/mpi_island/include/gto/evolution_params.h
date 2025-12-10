#ifndef PARALLEL_MPI_ISLAND_EVOLUTION_PARAMS_H
#define PARALLEL_MPI_ISLAND_EVOLUTION_PARAMS_H

typedef enum {
    RING = 0,
    HYPERCUBE = 1
} MigrationTopology;

typedef struct {
    int global_population_size;
    int max_iter;
    int num_vars; // number of decision variables (dimensions)
    double lower_bound;
    double upper_bound;
    int migration_freq;
    MigrationTopology topology;
    // Path to dataset CSV (null-terminated)
    char dataset_path[256];
    // Path to output directory (null-terminated)
    char output_dir[256];
    int start_row; // starting row index for subpopulation
} EvolutionParams;

#endif // PARALLEL_MPI_ISLAND_EVOLUTION_PARAMS_H
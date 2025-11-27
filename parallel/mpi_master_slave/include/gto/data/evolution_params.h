#ifndef PARALLEL_MPI_MASTER_SLAVE_EVOLUTION_PARAMS_H
#define PARALLEL_MPI_MASTER_SLAVE_EVOLUTION_PARAMS_H
#include <mpi.h>

typedef enum {
    TOPOLOGY_RING = 0,
    TOPOLOGY_ALL_TO_ALL = 1
} MigrationTopology;

typedef struct {
    int global_population_size;
    int max_iter;
    int num_vars; // number of decision variables (dimensions)
    double lower_bound;
    double upper_bound;
    int logging_freq;
    // Path to dataset CSV (null-terminated). Fixed-size so the struct can be used in MPI datatypes.
    char dataset_path[256];
    // Path to output directory (null-terminated)
    char output_dir[256];
} EvolutionParams;

void create_evolution_params_datatype(MPI_Datatype *out);

#endif // PARALLEL_MPI_MASTER_SLAVE_EVOLUTION_PARAMS_H

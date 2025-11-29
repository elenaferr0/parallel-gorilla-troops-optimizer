#include "gto/data/evolution_params.h"

#include <mpi.h>
#include <stddef.h>

void create_evolution_params_datatype(MPI_Datatype *out) {
    const int block_lengths[] = {1, 1, 1, 1, 1, 1, 256, 256};
    const MPI_Aint offsets[] = {
        offsetof(EvolutionParams, global_population_size),
        offsetof(EvolutionParams, max_iter),
        offsetof(EvolutionParams, num_vars),
        offsetof(EvolutionParams, lower_bound),
        offsetof(EvolutionParams, upper_bound),
        offsetof(EvolutionParams, logging_freq),
        offsetof(EvolutionParams, dataset_path),
        offsetof(EvolutionParams, output_dir),
    };
    const MPI_Datatype types[] = {MPI_INT, MPI_INT, MPI_INT, MPI_DOUBLE, MPI_DOUBLE, MPI_INT, MPI_CHAR, MPI_CHAR};

    MPI_CHECKED(MPI_Type_create_struct(8, block_lengths, offsets, types, out));
    MPI_CHECKED(MPI_Type_commit(out));
}

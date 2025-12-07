#ifndef PARALLEL_HYBRID_MASTER_SLAVE_GATHER_TYPE_H
#define PARALLEL_HYBRID_MASTER_SLAVE_GATHER_TYPE_H

#include <mpi.h>

// Create and commit an MPI datatype used for gathering doubles (positions + fitness)
// Returns MPI_SUCCESS on success, otherwise an MPI error code.
void create_gather_type(MPI_Datatype * gather_type);

#endif // PARALLEL_HYBRID_MASTER_SLAVE_GATHER_TYPE_H
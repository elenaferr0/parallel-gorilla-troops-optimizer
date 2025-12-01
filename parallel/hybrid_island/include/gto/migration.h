#ifndef PARALLEL_HYBRID_ISLAND_EMIGRATION_H
#define PARALLEL_HYBRID_ISLAND_EMIGRATION_H
#include <mpi.h>
#include "evolution_params.h"

void migration(const double *send_silverback, double *recv_buffer, int mpi_size, int mpi_rank, const MPI_Datatype *type,
               MigrationTopology topology);

void ring(const double *send_silverback, double *recv_buffer, int mpi_size, int mpi_rank, const MPI_Datatype *type);

void hypercube(const double *send_silverback, double *recv_buffer, int mpi_size, int mpi_rank,
               const MPI_Datatype *type);

#endif //PARALLEL_HYBRID_ISLAND_EMIGRATION_H
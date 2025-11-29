#ifndef PARALLEL_MPI_ISLAND_MPI_CHECKED_H
#define PARALLEL_MPI_ISLAND_MPI_CHECKED_H

#include <stdio.h>
#include <stdlib.h>
#include <mpi.h>

/**
 * @brief Macro to check the return code of an MPI function call.
 * If the return code (rc) is not MPI_SUCCESS, this macro prints an error
 * message containing the file name, line number, and the error code,
 * then calls MPI_Abort to terminate all processes.
 *
 * @param rc The integer return code from an MPI function (e.g., MPI_Comm_rank(...)).
 */
#define MPI_CHECKED(rc) \
if (rc != MPI_SUCCESS) { \
fprintf(stderr, "MPI Error in %s:%d. Code: %d. Aborting...\n",  __FILE__, __LINE__, rc); \
MPI_Abort(MPI_COMM_WORLD, rc); \
}

#endif // PARALLEL_MPI_ISLAND_MPI_CHECKED_H
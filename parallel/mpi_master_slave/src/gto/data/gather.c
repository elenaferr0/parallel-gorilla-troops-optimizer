#include "../../../include/gto/data/gather.h"

#include <mpi.h>
#include <stdlib.h>

#include "utils/mpi_checked.h"

// Create and commit a simple MPI datatype used for gathering doubles (positions + fitness)
// We create a contiguous type of 1 MPI_DOUBLE so the code can pass counts in terms of
// number of doubles while still allocating/ freeing the created type later.
void create_gather_type(MPI_Datatype *gather_type) {
    CHECKED(MPI_Type_contiguous(1, MPI_DOUBLE, gather_type));
    CHECKED(MPI_Type_commit(gather_type));
}

#include "gto/migration.h"

#include <mpi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <float.h>
#include <math.h>

void ring(const double *send_silverback, double *recv_buffer, const int mpi_size, const int mpi_rank,
          const MPI_Datatype *type) {
    // Ring topology: send to next, receive from previous
    const int send_to = (mpi_rank + 1) % mpi_size;
    const int recv_from = (mpi_rank - 1 + mpi_size) % mpi_size;

    // MPI_Sendrecv to avoid deadlocks
    MPI_Sendrecv((void *) send_silverback, 1, *type, send_to, 0,
                 recv_buffer, 1, *type, recv_from, 0,
                 MPI_COMM_WORLD, MPI_STATUS_IGNORE);
}

void hypercube(const double *send_silverback, double *recv_buffer, const int mpi_size, const int mpi_rank,
               const MPI_Datatype *type) {
    // Hypercube topology: each process exchanges data with partners obtained by flipping each bit of the rank (i.e., xor with 1<<dim)

    if (mpi_size <= 1) return;

    // Determine how many doubles compose the MPI type
    int type_size_bytes = 0;
    MPI_Type_size(*type, &type_size_bytes);
    const int doubles_in_type = (int) ((type_size_bytes + (int) sizeof(double) - 1) / (int) sizeof(double));
    if (doubles_in_type < 1) return;

    // number of dimensions
    int max_dim = 0;
    while ((1 << max_dim) < mpi_size) {
        max_dim++;
    }

    // Allocate temporary buffer for receiving a single neighbor's struct
    double *tmp_recv = (double *) malloc(doubles_in_type * sizeof(double));
    if (!tmp_recv) {
        fprintf(stderr, "hypercube: failed to allocate tmp_recv\n");
        return;
    }

    double best_fitness = DBL_MAX;
    // Initialize recv_buffer fitness slot to sentinel so callers can detect no-receive.
    // recv_buffer is expected to have space for doubles_in_type doubles
    if (recv_buffer != NULL) {
        recv_buffer[doubles_in_type - 1] = DBL_MAX;
    }

    for (int dim = 0; dim < max_dim; ++dim) {
        const int partner = mpi_rank ^ (1 << dim);

        // Use distinct tags per dimension to avoid message confusion
        const int tag = dim;

        MPI_Sendrecv((void *) send_silverback, 1, *type, partner, tag,
                     tmp_recv, 1, *type, partner, tag,
                     MPI_COMM_WORLD, MPI_STATUS_IGNORE);

        // Extract fitness from the last double of tmp_recv
        const double recv_fitness = tmp_recv[doubles_in_type - 1];

        // Keep the best (smallest) fitness migrant
        if (recv_fitness < best_fitness) {
            best_fitness = recv_fitness;
            // Copy the entire struct (as contiguous doubles) into recv_buffer
            memcpy(recv_buffer, tmp_recv, doubles_in_type * sizeof(double));
        }
    }

    free(tmp_recv);
}

void migration(const double *send_silverback, double *recv_buffer, const int mpi_size, const int mpi_rank,
               const MPI_Datatype *type, const MigrationTopology topology) {
    // If there's only one process, nothing to exchange
    if (mpi_size <= 1) return;

    if (topology == RING) {
        ring(send_silverback, recv_buffer, mpi_size, mpi_rank, type);
    } else if (topology == HYPERCUBE) {
        hypercube(send_silverback, recv_buffer, mpi_size, mpi_rank, type);
    }
}
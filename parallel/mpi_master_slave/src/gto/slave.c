#include "gto/slave.h"
#include "gto/data/data_exchange.h"
#include "gto/boundary_check.h"
#include "gto/group_formation.h"
#include "gto/column_mean.h"
#include "utils/probability_utils.h"
#include "math.h"
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <mpi.h>
#include <float.h>

#include "utils/mpi_checked.h"
#include "../../include/utils/timer.h"

void GTO_slave(const EvolutionParams *params, int variables_no, int mpi_rank, int mpi_size,
               int *convergence_iterations, double *convergence_values, int *num_stored, double *silverback,
               double *silverback_score, double *exec_timings) {
    const int subpop_size = compute_subpop_size(params->global_population_size, mpi_rank, mpi_size);
    const int recv_count = compute_recv_count_for_rank(params->global_population_size, mpi_rank, mpi_size,
                                                       variables_no);

    // Allocate buffer for receiving this rank's subpopulation data
    double *recv_buffer = (double *) malloc(recv_count * sizeof(double));

    if (!recv_buffer) {
        fprintf(stderr, "Memory allocation failed for recv_buffer\n");
        return;
    }

    double *mean_GX = (double *) malloc(variables_no * sizeof(double));
    if (!mean_GX) {
        fprintf(stderr, "Memory allocation failed for mean_GX\n");
        free(recv_buffer);
        return;
    }

    // We use MPI_DOUBLE for scatter/gather since counts are expressed in number of doubles

    const double p = 0.03;
    const double beta = 3.0;
    const double w = 0.8;

    // Keep track of this rank's best-known solution across iterations
    // Use NAN as initial sentinel so we can tell if the slave ever found/received a valid value
    double local_best_score = DBL_MAX;
    double *local_best_pos = (double *) malloc(variables_no * sizeof(double));
    if (!local_best_pos) {
        fprintf(stderr, "Memory allocation failed for local_best_pos\n");
        free(mean_GX);
        free(recv_buffer);
        return;
    }

    int conv_index = 0;
    int step = params->max_iter / 100;
    if (step == 0) step = 1;

    // Mark end of slave initialization
    char tick_label[128];
    snprintf(tick_label, sizeof(tick_label), "slave %d initialized", mpi_rank);
    log_stage_time(tick_label);

    for (int it = 1; it <= params->max_iter; it++) {
        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d start", mpi_rank, it);
        log_stage_time(tick_label);

        const double F = cos(2.0 * unif_0_1()) + 1.0;
        const double l = unif_in(-1.0, 1.0);

        const double C = F * (1.0 - (double) it / params->max_iter);
        const double L = C * l;

        // 2. Receive a subset of gorillas from master and the global silverback
        // Using MPI_Scatterv each rank receives different amount of data
        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d scatter wait", mpi_rank, it);
        log_stage_time(tick_label);
        MPI_Scatterv(NULL, NULL, NULL, MPI_DOUBLE,
                     recv_buffer, recv_count, MPI_DOUBLE, 0, MPI_COMM_WORLD);
        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d scatter done", mpi_rank, it);
        log_stage_time(tick_label);

        // Unpack received data
        double *X = NULL;
        double *pop_fit = NULL;
        double *recv_silverback = NULL;
        double recv_silverback_score = DBL_MAX;

        unpack_master_subpop(recv_buffer, subpop_size, variables_no, &X, &pop_fit, &recv_silverback,
                             &recv_silverback_score);
        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d unpack done", mpi_rank, it);
        log_stage_time(tick_label);
        printf("[%d] iteration %d receiving subpop_size=%d, variables_no=%d, silverback_score=%.4f from master\n",
               mpi_rank,
               it, subpop_size, variables_no, recv_silverback_score);

        // Allocate memory for temporary population
        double *GX = (X != NULL) ? (double *) malloc(subpop_size * variables_no * sizeof(double)) : NULL;

        if (!X || !pop_fit || !recv_silverback || !GX) {
            fprintf(stderr, "Memory allocation failed in slave iteration %d\n", it);
            free(X);
            free(pop_fit);
            free(recv_silverback);
            free(GX);
            free(local_best_pos);
            free(mean_GX);
            free(recv_buffer);
            return;
        }

        // 4. Compute GTO logic: exploration and exploitation using the received global silverback
        // Exploration Phase
        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d compute start", mpi_rank, it);
        log_stage_time(tick_label);
        for (int i = 0; i < subpop_size; i++) {
            const int i_rand = rand() % subpop_size;

            if (unif_0_1() < p) {
                // R1: Randomly migrate
                for (int j = 0; j < variables_no; j++) {
                    GX[i * variables_no + j] = unif_in(params->lower_bound, params->upper_bound);
                }
            } else {
                if (unif_0_1() >= 0.5) {
                    // R2: Move to another gorilla
                    for (int j = 0; j < variables_no; j++) {
                        const double Zj = unif_in(-C, C);
                        const double Hj = Zj * X[i * variables_no + j];
                        GX[i * variables_no + j] = unif_in(-C, 1.0 - C) * X[i_rand * variables_no + j] + L * Hj;
                    }
                } else {
                    // R3: Move based on all other gorillas
                    for (int j = 0; j < variables_no; j++) {
                        const double diff1 = X[i * variables_no + j] - GX[i_rand * variables_no + j];
                        const double term = L * diff1 + unif_in(0.0, diff1);
                        GX[i * variables_no + j] = X[i * variables_no + j] - L * term;
                    }
                }
            }
        }

        boundary_check(GX, subpop_size, variables_no, params->lower_bound, params->upper_bound);

        group_formation(subpop_size, variables_no, &recv_silverback_score, recv_silverback, X, GX, pop_fit);

        // Exploitation Phase
        column_mean(GX, subpop_size, variables_no, mean_GX);

        // If master did not provide a valid silverback (sent DBL_MAX), fall back to using mean_GX
        const double *silverback_ptr = recv_silverback;
        if (recv_silverback_score == DBL_MAX) {
            silverback_ptr = mean_GX;
        }

        for (int i = 0; i < subpop_size; i++) {
            if (C >= w) {
                // R4: Following the Silverback
                for (int j = 0; j < variables_no; j++) {
                    const double g = pow(2.0, L);
                    const double delta_j = pow(fabs(mean_GX[j]), g);
                    const double delta = pow(delta_j, 1.0 / g);

                    GX[i * variables_no + j] = L * delta * (X[i * variables_no + j] - silverback_ptr[j]) + X[
                                                   i * variables_no + j];
                }
            } else {
                // R5: Co-existence
                // Generate h: a vector or scalar of normally distributed random numbers
                double h_vector[variables_no];
                if (unif_0_1() >= 0.5) {
                    // h is a vector of randn (size variables_no)
                    for (int k = 0; k < variables_no; k++) {
                        h_vector[k] = randn();
                    }
                } else {
                    // h is a scalar randn applied to all dimensions
                    const double h_scalar = randn();
                    for (int k = 0; k < variables_no; k++) {
                        h_vector[k] = h_scalar;
                    }
                }

                for (int j = 0; j < variables_no; j++) {
                    const double r1 = unif_0_1();
                    const double term = (2.0 * r1 - 1.0) * (silverback_ptr[j] - X[i * variables_no + j]);

                    GX[i * variables_no + j] = silverback_ptr[j] - term * (beta * h_vector[j]);
                }
            }
        }

        boundary_check(GX, subpop_size, variables_no, params->lower_bound, params->upper_bound);

        group_formation(subpop_size, variables_no, &recv_silverback_score, recv_silverback, X, GX, pop_fit);

        // Update this rank's cumulative local best (best seen so far across iterations).
        // silverback_score is provided by the master in the received data; it may be finite.
        if (recv_silverback_score < local_best_score) {
            local_best_score = recv_silverback_score;
            for (int j = 0; j < variables_no; j++) {
                local_best_pos[j] = recv_silverback[j];
            }
        }

        // Record the local cumulative best for this iteration if buffer provided. Keep NaN if still unset.
        if (it % step == 0 || it == params->max_iter) {
            convergence_iterations[conv_index] = it;
            convergence_values[conv_index] = local_best_score;
            conv_index++;
            printf("[%d] iteration %d local_best_score=%.4f\n", mpi_rank, it, local_best_score);
        }

        // 6. Pack and send the final updated positions and fitnesses back to the master
        // Only send positions and fitness, no silverback data
        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d pack start", mpi_rank, it);
        log_stage_time(tick_label);
        double *send_back_buffer = pack_slave_subpop(X, pop_fit, subpop_size, variables_no);

        if (!send_back_buffer) {
            fprintf(stderr, "Error: cannot alloccate memory for send_back_buffer");
            CHECKED(MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE));
        }
        // Calculate gather count for this rank (only positions and fitness)
        const int gather_count = compute_gather_buffer_size(subpop_size, variables_no);

        // Gather using MPI_DOUBLE since buffer is contiguous doubles
        MPI_Gatherv(send_back_buffer, gather_count, MPI_DOUBLE,
                    NULL, NULL, NULL, MPI_DOUBLE, 0, MPI_COMM_WORLD);
        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d gather done", mpi_rank, it);
        log_stage_time(tick_label);
        free(send_back_buffer);

        snprintf(tick_label, sizeof(tick_label), "slave %d iteration %d end", mpi_rank, it);
        log_stage_time(tick_label);

        free(GX);
        free(X);
        free(pop_fit);
        free(recv_silverback);
    }

    // Return this rank's best found solution and score to caller
    if (silverback != NULL) {
        for (int j = 0; j < variables_no; j++) {
            silverback[j] = local_best_pos[j];
        }
    }
    if (silverback_score != NULL) {
        *silverback_score = local_best_score;
    }

    *num_stored = conv_index;
    printf("Slave finished execution 1.\n");

    free(local_best_pos);
    free(mean_GX);
    free(recv_buffer);

    snprintf(tick_label, sizeof(tick_label), "slave %d finished", mpi_rank);
    log_stage_time(tick_label);
    printf("Slave finished execution 2.\n");
}

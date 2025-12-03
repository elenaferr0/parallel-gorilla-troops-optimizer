#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <float.h>
#include <string.h>

#include "gto/gorilla_troops_optimizer.h"

#include "gto/init.h"
#include "gto/objective_function.h"
#include "gto/boundary_check.h"
#include "utils/probability_utils.h"
#include "gto/group_formation.h"
#include "gto/migration.h"
#include "utils/timer.h"
#include <omp.h>


// All matrices (X, GX, Silverback) are handled as 1D arrays: Row-Major Order [pop_size * variables_no]
void GTO(const int pop_size, const EvolutionParams *params, const int variables_no,
         double *silverback_score, double *silverback, int *convergence_iterations, double *convergence_values,
         int *num_stored,
         const int mpi_size, const int mpi_rank) {
    // 1. Initialization
    *silverback_score = DBL_MAX;

    // Track whether we've already logged the event of silverback reaching (near) zero
    int silverback_zero_logged = 0;

    // Allocate memory for population and temporary population
    double *X = malloc(pop_size * variables_no * sizeof(double));
    double *GX = malloc(pop_size * variables_no * sizeof(double));
    double *pop_fit = malloc(pop_size * sizeof(double));
    double *mean_GX = malloc(variables_no * sizeof(double)); // For R4 Mean calculation

    if (!X || !GX || !pop_fit || !mean_GX) {
        fprintf(stderr, "Memory allocation failed.\n");
        // Clean up already allocated memory and exit gracefully
        free(X);
        free(GX);
        free(pop_fit);
        free(mean_GX);
        return;
    }

    tick("island/initialization/start");
    initialization(X, pop_size, variables_no, params->dataset_path);
    tick("island/initialization/end");

    // 2. Initial Fitness Evaluation
    double local_min_score = *silverback_score;
    int best_index = -1;

    int omp_num_threads = omp_get_max_threads();
    printf("Using %d OpenMP threads for fitness evaluation.\n", omp_num_threads);

    #pragma omp parallel \
        shared(X, pop_fit, silverback_score) \
        private(best_index, local_min_score)
    {
        // Private variable for each thread to find the best solution in its assigned chunk
        double thread_best_score = *silverback_score;
        int thread_best_index = -1;

        #pragma omp for nowait
        for (int i = 0; i < pop_size; i++) {
            const double *current_solution = &X[i * variables_no];
            pop_fit[i] = objective_function(current_solution, variables_no);

            if (pop_fit[i] < thread_best_score) {
                thread_best_score = pop_fit[i];
                thread_best_index = i;
            }
        }

        // Step 2: Global update of the best score and index
        // Use a critical section only once per thread to check its best result against the global best
        #pragma omp critical (update_local_min)
        {
            if (thread_best_score < local_min_score) {
                local_min_score = thread_best_score;
                best_index = thread_best_index;
            }
        }
    }

    // Step 3: Sequential final update of the silverback (outside the parallel region)
    if (best_index != -1) {
        // A better solution was found in the parallel phase
        *silverback_score = local_min_score;
        const double *best_solution = &X[best_index * variables_no];
        for (int j = 0; j < variables_no; j++) {
            silverback[j] = best_solution[j];
        }
    }

    if (fabs(*silverback_score) < 1e-12 && !silverback_zero_logged) {
        tick("silverback/reached/zero");
        silverback_zero_logged = 1;
    }

    // Copy initial X to GX
    for (int i = 0; i < pop_size * variables_no; i++) {
        GX[i] = X[i];
    }

    // 3. Control Parameters
    const double p = 0.03;
    const double beta = 3.0;
    const double w = 0.8;

    int conv_index = 0;
    int step = params->max_iter / 100;
    if (step == 0) step = 1;

    MPI_Datatype silverback_type;
    build_silverback_type(variables_no, &silverback_type);

    char tick_label[128];

    // 4. Main Loop
    for (int it = 1; it <= params->max_iter; it++) {
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/start", it);
        tick(tick_label);

        const double F = cos(2.0 * unif_0_1()) + 1.0;
        const double l = unif_in(-1.0, 1.0);

        const double C = F * (1.0 - (double) it / params->max_iter);
        const double L = C * l;

        // Exploration Phase
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/start", it);
        tick(tick_label);
        for (int i = 0; i < pop_size; i++) {
            const int i_rand = rand() % pop_size;

            if (unif_0_1() < p) {
                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/R1/start", it);
                tick(tick_label);
                // R1: Randomly migrate
                for (int j = 0; j < variables_no; j++) {
                    const int ij = i * variables_no + j;
                    GX[ij] = unif_in(params->lower_bound, params->upper_bound);
                }
                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/R1/end", it);
                tick(tick_label);
            } else {
                if (unif_0_1() >= 0.5) {
                    snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/R2/start", it);
                    tick(tick_label);
                    // R2: Move to another gorilla
                    for (int j = 0; j < variables_no; j++) {
                        const int ij = i * variables_no + j;
                        const double Zj = unif_in(-C, C);
                        const double Hj = Zj * X[ij];
                        GX[ij] = unif_in(-C, 1.0 - C) * X[i_rand * variables_no + j] + L * Hj;
                    }
                    snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/R2/end", it);
                    tick(tick_label);
                } else {
                    // R3: Move based on all other gorillas
                    snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/R3/start", it);
                    tick(tick_label);
                    for (int j = 0; j < variables_no; j++) {
                        const int ij = i * variables_no + j;
                        const double diff1 = X[i * variables_no + j] - GX[i_rand * variables_no + j];
                        const double term = L * diff1 + unif_in(0.0, diff1);
                        GX[ij] = X[ij] - L * term;
                    }
                    snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/R3/end", it);
                    tick(tick_label);
                }
            }
        }
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploration/end", it);
        tick(tick_label);

        snprintf(tick_label, sizeof(tick_label), "iteration/%d/first-boundary-check/start", it);
        tick(tick_label);
        boundary_check(GX, pop_size, variables_no, params->lower_bound, params->upper_bound);
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/first-boundary-check/end", it);
        tick(tick_label);

        snprintf(tick_label, sizeof(tick_label), "iteration/%d/first-group-formation/start", it);
        tick(tick_label);
        group_formation(pop_size, variables_no, silverback_score, silverback, X, GX, pop_fit);
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/first-group_formation/end", it);
        tick(tick_label);

        // Exploitation Phase
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/start", it);
        tick(tick_label);
        for (int i = 0; i < pop_size; i++) {
            if (C >= w) {
                // R4: Following the Silverback
                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R4/start", it);
                tick(tick_label);
                for (int j = 0; j < variables_no; j++) {
                    const int ij = i * variables_no + j;
                    const double g = pow(2.0, L);
                    const double delta_j = pow(fabs(mean_GX[j]), g);
                    const double delta = pow(delta_j, 1.0 / g);

                    GX[ij] = L * delta * (X[ij] - silverback[j]) + X[ij];
                }
                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R4/end", it);
                tick(tick_label);
            } else {
                // R5: Co-existence
                // Generate h: a vector or scalar of normally distributed random numbers
                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R5/start", it);
                tick(tick_label);

                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R5/generate-h/start", it);
                tick(tick_label);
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
                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R5/generate-h/end", it);
                tick(tick_label);

                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R5/update-GX/start", it);
                tick(tick_label);
                for (int j = 0; j < variables_no; j++) {
                    const int ij = i * variables_no + j;
                    const double r1 = unif_0_1();
                    const double term = (2.0 * r1 - 1.0) * (silverback[j] - X[ij]);

                    GX[ij] = silverback[j] - term * (beta * h_vector[j]);
                }
                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R5/update-GX/end", it);
                tick(tick_label);

                snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/R5/end", it);
                tick(tick_label);
            }
        }
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/exploitation/end", it);
        tick(tick_label);

        snprintf(tick_label, sizeof(tick_label), "iteration/%d/second-boundary-check/start", it);
        tick(tick_label);
        boundary_check(GX, pop_size, variables_no, params->lower_bound, params->upper_bound);
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/second-boundary-check/end", it);
        tick(tick_label);

        snprintf(tick_label, sizeof(tick_label), "iteration/%d/second-group-formation/start", it);
        tick(tick_label);
        group_formation(pop_size, variables_no, silverback_score, silverback, X, GX, pop_fit);
        snprintf(tick_label, sizeof(tick_label), "iteration/%d/second-group-formation/end", it);
        tick(tick_label);

        if (it % step == 0 || it == params->max_iter) {
            convergence_iterations[conv_index] = it;
            convergence_values[conv_index] = *silverback_score;
            conv_index++;
            printf("In Iteration %d, best estimation of the global optimum is %4.18f \n", it, *silverback_score);
        }

        if (it % params->migration_freq == 0) {
            snprintf(tick_label, sizeof(tick_label), "iteration/%d/migration/start", it);
            tick(tick_label);
            double *send_buffer = malloc((variables_no + 1) * sizeof(double));
            if (!send_buffer) {
                fprintf(stderr, "Memory allocation failed for send_buffer.\n");
                continue;
            }
            memcpy(send_buffer, silverback, variables_no * sizeof(double));
            send_buffer[variables_no] = *silverback_score;
            double *recv_silverback = malloc((variables_no + 1) * sizeof(double));

            snprintf(tick_label, sizeof(tick_label), "iteration/%d/migration/migration-call/start", it);
            tick(tick_label);
            migration(send_buffer, recv_silverback, mpi_size, mpi_rank, &silverback_type, params->topology);
            snprintf(tick_label, sizeof(tick_label), "iteration/%d/migration/migration-call/end", it);
            tick(tick_label);

            snprintf(tick_label, sizeof(tick_label), "iteration/%d/migration/apply-policy/start", it);
            tick(tick_label);
            apply_immigration_policy(pop_size, variables_no, silverback_score, silverback, X, GX, pop_fit,
                                     recv_silverback);
            snprintf(tick_label, sizeof(tick_label), "iteration/%d/migration/apply-policy/end", it);
            tick(tick_label);

            free(send_buffer);
            free(recv_silverback);
            snprintf(tick_label, sizeof(tick_label), "iteration/%d/migration/end", it);
            tick(tick_label);
        }

        snprintf(tick_label, sizeof(tick_label), "iteration/%d/end", it);
        tick(tick_label);
    }

    *num_stored = conv_index;

    // 5. Cleanup
    MPI_Type_free(&silverback_type);
    free(X);
    free(GX);
    free(pop_fit);
    free(mean_GX);
}

void build_silverback_type(const int variables_no, MPI_Datatype *out) {
    const int blocklengths[2] = {variables_no, 1};
    const MPI_Aint displs[2] = {0, variables_no * sizeof(double)};
    const MPI_Datatype types[2] = {MPI_DOUBLE, MPI_DOUBLE};
    MPI_Type_create_struct(2, blocklengths, displs, types, out);
    MPI_Type_commit(out);
}

void apply_immigration_policy(const int pop_size, const int variables_no, double *silverback_score, double *silverback,
                              double *X, double *GX, double *pop_fit, const double *recv_silverback) {
    int to_be_replaced = -1;
    double worst_fitness = -DBL_MAX;
    // Identify the worst gorilla in the population
    for (int i = 0; i < pop_size; i++) {
        if (pop_fit[i] > worst_fitness) {
            worst_fitness = pop_fit[i];
            to_be_replaced = i;
        }
    }

    const double recv_fitness = recv_silverback[variables_no];

    if (recv_fitness < pop_fit[to_be_replaced]) {
        // Replace the worst gorilla with the received silverback
        for (int j = 0; j < variables_no; j++) {
            X[to_be_replaced * variables_no + j] = recv_silverback[j];
            GX[to_be_replaced * variables_no + j] = recv_silverback[j];
        }
        pop_fit[to_be_replaced] = recv_fitness;

        // Update local silverback if necessary
        if (pop_fit[to_be_replaced] < *silverback_score) {
            *silverback_score = pop_fit[to_be_replaced];
            for (int j = 0; j < variables_no; j++) {
                silverback[j] = X[to_be_replaced * variables_no + j];
            }
        }
    }
}

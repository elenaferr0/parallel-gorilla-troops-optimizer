#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <float.h> // For DBL_MAX

#include "gto/gorilla_troops_optimizer.h"
#include "gto/init.h"
#include "gto/objective_function.h"
#include "gto/boundary_check.h"
#include "utils/probability_utils.h"
#include "gto/column_mean.h"
#include "gto/group_formation.h"
#include "utils/timer.h"

// All matrices (X, GX, Silverback) are handled as 1D arrays: Row-Major Order [pop_size * variables_no]
void GTO(const int pop_size, const int max_iter, const double lower_bound, const double upper_bound,
         const int variables_no,
         double *silverback_score, double *silverback, int *convergence_iterations, double *convergence_values,
         int *num_stored, const char *dataset_path, double *exec_timings) {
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

    initialization(X, pop_size, variables_no, upper_bound, lower_bound, dataset_path);

    exec_timings[1] = get_elapsed_time();

    // 2. Initial Fitness Evaluation
    for (int i = 0; i < pop_size; i++) {
        const double *current_solution = &X[i * variables_no];
        pop_fit[i] = objective_function(current_solution, variables_no);

        if (pop_fit[i] < *silverback_score) {
            *silverback_score = pop_fit[i];
            for (int j = 0; j < variables_no; j++) {
                silverback[j] = X[i * variables_no + j];
            }
        }
    }

    if (*silverback_score == 0 && !silverback_zero_logged) {
        log_stage_time("silverback reached 0");
        silverback_zero_logged = 1;
    }

    // Copy initial X to GX
    for (int i = 0; i < pop_size * variables_no; i++) {
        GX[i] = X[i];
    }

    // Mark initialization complete for benchmarking
    log_stage_time("serial initialized");

    // 3. Control Parameters
    const double p = 0.03;
    const double beta = 3.0;
    const double w = 0.8;

    int conv_index = 0;
    int step = max_iter / 100;
    if (step == 0) step = 1;

    char tick_label[128];

    // 4. Main Loop
    for (int it = 1; it <= max_iter; it++) {
        snprintf(tick_label, sizeof(tick_label), "iteration %d start", it);
        log_stage_time(tick_label);

        const double F = cos(2.0 * unif_0_1()) + 1.0;
        const double C = F * (1.0 - (double) it / max_iter);
        const double l = unif_in(-1.0, 1.0); // random value in [-1, 1]
        const double L = C * l;

        // Exploration Phase
        snprintf(tick_label, sizeof(tick_label), "iteration %d compute start", it);
        log_stage_time(tick_label);
        for (int i = 0; i < pop_size; i++) {
            const int i_rand = rand() % pop_size;

            if (unif_0_1() < p) {
                // R1: Randomly migrate
                for (int j = 0; j < variables_no; j++) {
                    GX[i * variables_no + j] = unif_in(lower_bound, upper_bound);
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
        snprintf(tick_label, sizeof(tick_label), "iteration %d compute done", it);
        log_stage_time(tick_label);

        boundary_check(GX, pop_size, variables_no, lower_bound, upper_bound);

        group_formation(pop_size, variables_no, silverback_score, silverback, X, GX, pop_fit);
        snprintf(tick_label, sizeof(tick_label), "iteration %d group_formation done", it);
        log_stage_time(tick_label);

        // Exploitation Phase
        column_mean(GX, pop_size, variables_no, mean_GX);
        snprintf(tick_label, sizeof(tick_label), "iteration %d column_mean done", it);
        log_stage_time(tick_label);

        for (int i = 0; i < pop_size; i++) {
            if (C >= w) {
                // R4: Following the Silverback
                // MATLAB: g=2^C; delta= (abs(mean_GX).^g).^(1/g); GX(i,:)=C*delta.*(X(i,:)-Silverback)+X(i,:);
                for (int j = 0; j < variables_no; j++) {
                    const double g = pow(2.0, L);
                    // delta_j = (abs(mean_GX[j])^g)^(1/g)
                    const double delta_j = pow(fabs(mean_GX[j]), g); // First part: abs(mean(GX)).^g
                    const double delta = pow(delta_j, 1.0 / g); // Second part: .^(1/g)

                    // GX(i,j) = C * delta * (X(i,j) - Silverback[j]) + X(i,j)
                    GX[i * variables_no + j] = L * delta * (X[i * variables_no + j] - silverback[j]) + X[
                                                   i * variables_no + j];
                }
            } else {
                // R5: Co-existence
                // MATLAB: if rand>=0.5, h=randn(1,variables_no); else, h=randn(1,1); end
                // MATLAB: GX(i,:)= Silverback-(Silverback*(2*r1-1)-X(i,:)*(2*r1-1)).*(Beta*h);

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

                    // term = Silverback[j] * (2*r1-1) - X[i,j] * (2*r1-1)
                    const double term = (2.0 * r1 - 1.0) * (silverback[j] - X[i * variables_no + j]);

                    // GX(i,j) = Silverback[j] - term * (beta * h_vector[j])
                    GX[i * variables_no + j] = silverback[j] - term * (beta * h_vector[j]);
                }
            }
        }

        boundary_check(GX, pop_size, variables_no, lower_bound, upper_bound);

        group_formation(pop_size, variables_no, silverback_score, silverback, X, GX, pop_fit);

        if (it % step == 0 || it == max_iter) {
            convergence_iterations[conv_index] = it;
            convergence_values[conv_index] = *silverback_score;
            conv_index++;
            printf("In Iteration %d, best estimation of the global optimum is %4.18f \n", it, *silverback_score);
        }

        snprintf(tick_label, sizeof(tick_label), "iteration %d end", it);
        log_stage_time(tick_label);
    }

    *num_stored = conv_index;

    // 5. Cleanup
    free(X);
    free(GX);
    free(pop_fit);
    free(mean_GX);
}
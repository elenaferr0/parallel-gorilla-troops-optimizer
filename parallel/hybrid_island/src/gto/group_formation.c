#include "gto/group_formation.h"
#include "gto/objective_function.h"
#include <omp.h>

void group_formation(const int pop_size, const int variables_no, double *silverback_score, double *silverback,
                     double *X, double *GX, double *pop_fit, int n_threads) {

    #pragma omp parallel for num_threads(n_threads)
    for (int i = 0; i < pop_size; i++) {
        const double *current_gx = &GX[i * variables_no];
        const double new_fit = objective_function(current_gx, variables_no, n_threads);

        if (new_fit < pop_fit[i]) {
            pop_fit[i] = new_fit;
            for (int j = 0; j < variables_no; j++) {
                X[i * variables_no + j] = GX[i * variables_no + j];
            }
        }

        #pragma omp critical
        if (new_fit < *silverback_score) {
            *silverback_score = new_fit;
            for (int j = 0; j < variables_no; j++) {
                silverback[j] = GX[i * variables_no + j];
            }
        }
    }
}
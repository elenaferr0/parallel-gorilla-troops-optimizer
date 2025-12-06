#ifndef SERIAL_GORILLA_TROOPS_OPTIMIZER_H
#define SERIAL_GORILLA_TROOPS_OPTIMIZER_H

// Main GTO optimizer function
// If dataset_path is non-NULL, the initial population will be read from that CSV file.
void GTO(int pop_size, int max_iter, double lower_bound, double upper_bound, int variables_no,
         double *silverback_score, double *silverback, int *convergence_iterations, double *convergence_values,
         int *num_stored,
         const char *dataset_path, double *exec_timings);

#endif // SERIAL_GORILLA_TROOPS_OPTIMIZER_H
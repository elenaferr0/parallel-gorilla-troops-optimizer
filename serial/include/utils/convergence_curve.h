#ifndef SERIAL_CONVERGENCE_CURVE_H
#define SERIAL_CONVERGENCE_CURVE_H

// Write convergence curve to CSV into the provided output directory
void write_convergence_csv(const int *iterations, const double *values, int num_points, const char *output_dir);

#endif //SERIAL_CONVERGENCE_CURVE_H
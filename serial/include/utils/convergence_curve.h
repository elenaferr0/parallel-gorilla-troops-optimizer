#ifndef SERIAL_CONVERGENCE_CURVE_H
#define SERIAL_CONVERGENCE_CURVE_H

// Write convergence curve to CSV into the provided output directory
void write_convergence_csv(const double *convergence_curve, int max_iter, const char *output_dir);

#endif //SERIAL_CONVERGENCE_CURVE_H
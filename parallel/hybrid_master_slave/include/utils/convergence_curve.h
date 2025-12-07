#ifndef PARALLEL_HYBRID_MASTER_SLAVE_CONVERGENCE_CURVE_H
#define PARALLEL_HYBRID_MASTER_SLAVE_CONVERGENCE_CURVE_H

void write_convergence_csv(const int rank, const int *iterations, const double *values, const int num_points,
                           const char *output_dir);

#endif //PARALLEL_HYBRID_MASTER_SLAVE_CONVERGENCE_CURVE_H
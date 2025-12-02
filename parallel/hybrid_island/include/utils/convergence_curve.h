#ifndef HYBRID_ISLAND_CONVERGENCE_CURVE_H
#define HYBRID_ISLAND_CONVERGENCE_CURVE_H

void write_convergence_csv(const int rank, const int *iterations, const double *values, const int num_points,
                           const char *output_dir);

#endif //HYBRID_ISLAND_CONVERGENCE_CURVE_H
#ifndef PARALLEL_HYBRID_ISLAND_CONVERGENCE_CURVE_H
#define PARALLEL_HYBRID_ISLAND_CONVERGENCE_CURVE_H

void write_convergence_csv(const int rank, const double *convergence_curve, const int max_iter, const char *output_dir);

#endif //PARALLEL_HYBRID_ISLAND_CONVERGENCE_CURVE_H
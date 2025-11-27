#ifndef PARALLEL_MPI_MASTER_SLAVE_CONVERGENCE_CURVE_H
#define PARALLEL_MPI_MASTER_SLAVE_CONVERGENCE_CURVE_H

void write_convergence_csv(const int rank, const double *convergence_curve, const int max_iter, const char *output_dir);

#endif //PARALLEL_MPI_MASTER_SLAVE_CONVERGENCE_CURVE_H
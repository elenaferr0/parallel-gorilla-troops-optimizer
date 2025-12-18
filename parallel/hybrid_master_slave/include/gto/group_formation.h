#ifndef PARALLEL_MPI_ISLAND_GROUP_FORMATION_H
#define PARALLEL_MPI_ISLAND_GROUP_FORMATION_H

void group_formation(int pop_size, int variables_no, double *silverback_score, double *silverback, double *X,
                     double *GX, double *pop_fit, int n_threads);

#endif //PARALLEL_MPI_ISLAND_GROUP_FORMATION_H
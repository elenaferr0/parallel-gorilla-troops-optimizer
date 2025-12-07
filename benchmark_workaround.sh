#!/bin/bash

PROJ_ROOT="$HOME/hpc_unitn"
PROJECTS=(
  "$PROJ_ROOT/serial"
  "$PROJ_ROOT/parallel/mpi_island"
  "$PROJ_ROOT/parallel/mpi_master_slave"
  "$PROJ_ROOT/parallel/hybrid_island"
)

# constants for all runs
MAX_ITERS=50000
LB=-100
UB=100
NUM_VARS=100

# varying parameters for all runs
POP_SIZES=(128 256 512)

# project-specific parameters
# mpi_island, hybrid_island:
MIGRATION_FREQ=100
TOPOLOGIES=(0 1)

# hybrid_island:
#OMP_NUM_THREADS_COUNT=(8 16 32 64)
OMP_NUM_THREADS_COUNT=(8 16)

# mpi_island, mpi_master_slave, hybrid_island:
N_PROCESSORS=(1 2 4 8 16 32 64)

# clean previous builds and outputs (silently)
make clean-all > /dev/null
make clean-outputs > /dev/null

# build projects
for PROJECT in "${PROJECTS[@]}"; do
  make -C "$PROJECT" clean > /dev/null
  make -C "$PROJECT" > /dev/null || { echo "Build failed for $PROJECT"; exit 1; }
done

SUBMISSIONS=()

# Submit jobs for serial project
for POP_SIZE in "${POP_SIZES[@]}"; do
  DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
  SUBMISSIONS+=("cd '$PROJ_ROOT/serial' && qsub -l select=1:ncpus=1:mem=2gb -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\" ./run.sh && echo \"Submitted job for project: serial with population size: $POP_SIZE\"")
done

# Submit jobs for mpi_island project
for POP_SIZE in "${POP_SIZES[@]}"; do
  for TOPOLOGY in "${TOPOLOGIES[@]}"; do
    for N_PROCESSOR in "${N_PROCESSORS[@]}"; do
      DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
      SUBMISSIONS+=("cd '$PROJ_ROOT/parallel/mpi_island' && qsub -l select=$N_PROCESSOR:ncpus=1:mem=2gb -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,N_PROCESSORS=$N_PROCESSOR ./run.sh && echo \"Submitted job for project: mpi_island with population size: $POP_SIZE, topology: $TOPOLOGY, N_PROCESSORS: $N_PROCESSOR\"")
    done
  done
done

# Submit jobs for mpi_master_slave project
for POP_SIZE in "${POP_SIZES[@]}"; do
  for N_PROCESSOR in "${N_PROCESSORS[@]}"; do
    DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
    SUBMISSIONS+=("cd '$PROJ_ROOT/parallel/mpi_master_slave' && qsub -l select=$N_PROCESSOR:ncpus=1:mem=2gb -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",N_PROCESSORS=$N_PROCESSOR ./run.sh && echo \"Submitted job for project: mpi_master_slave with population size: $POP_SIZE, N_PROCESSORS: $N_PROCESSOR\"")
  done
done

# Submit jobs for hybrid_island project
for POP_SIZE in "${POP_SIZES[@]}"; do
  for TOPOLOGY in "${TOPOLOGIES[@]}"; do
    for OMP_NUM_THREADS in "${OMP_NUM_THREADS_COUNT[@]}"; do
      for N_PROCESSOR in "${N_PROCESSORS[@]}"; do
        DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
        total_cpus=$((N_PROCESSOR * OMP_NUM_THREADS))
        SUBMISSIONS+=("cd '$PROJ_ROOT/parallel/hybrid_island' && qsub -l select=1:ncpus=$total_cpus:mem=16gb -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,OMP_NUM_THREADS=$OMP_NUM_THREADS,N_PROCESSORS=$N_PROCESSOR ./run.sh && echo \"Submitted job for project: hybrid_island with population size: $POP_SIZE, topology: $TOPOLOGY, OMP_NUM_THREADS: $OMP_NUM_THREADS, N_PROCESSORS: $N_PROCESSOR\"")
      done
    done
  done
done

# Batch submission
for cmd in "${SUBMISSIONS[@]}"; do
  while true; do
    num_jobs=$(qstat -u $USER | grep -c '^[0-9]')
    if (( num_jobs < 20 )); then
      eval "$cmd"
      echo "Executed: $cmd"
      break
    else
      sleep 5
    fi
  done
done

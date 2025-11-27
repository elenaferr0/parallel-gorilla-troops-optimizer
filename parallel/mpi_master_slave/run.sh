#!/bin/bash
#PBS -N gto_mpi_master_slave
#PBS -o ./out
#PBS -e ./err
#PBS -l select=2:ncpus=1:mem=2gb
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -q short_cpuQ

module load mpich-3.2

# Defaults (can be overridden by environment variables)
NUM_VARS=${NUM_VARS:-50}
GLOBAL_POP_SIZE=${GLOBAL_POP_SIZE:-50}
MAX_ITERS=${MAX_ITERS:-10000}
LB=${LB:- -100}
UB=${UB:-100}
LOGGING_FREQ=${LOGGING_FREQ:-100}
DATASET=${DATASET:-"$HOME/dataset/random-50-50.csv"}

NPROCS=${NPROCS:-2}

OUTPUT_DIR=${OUTPUT_DIR:-"$HOME/hpc_unitn/parallel/mpi_master_slave/output"}
mkdir -p "$OUTPUT_DIR"
export OUTPUT_DIR

# Require DATASET env var — no fallback
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi

mpirun.actual -n 2 "$HOME/hpc_unitn/bin/gto_mpi_master_slave" "$DATASET" $GLOBAL_POP_SIZE $MAX_ITERS $LB $UB $MIGRATION_FREQ $TOPOLOGY "$OUTPUT_DIR"

#!/bin/bash
#PBS -N gto_mpi_island
#PBS -o ./out
#PBS -e ./err
#PBS -l select=2:ncpus=1:mem=2gb
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -q short_cpuQ

module load mpich-3.2

# Defaults (can be overridden via env vars)
PROJ_ROOT=${PROJ_ROOT:-"$HOME/hpc_unitn"}

NUM_VARS=${NUM_VARS:-50}
GLOBAL_POP_SIZE=${GLOBAL_POP_SIZE:-50}
MAX_ITERS=${MAX_ITERS:-50000}
LB=${LB:- -100}
UB=${UB:-100}
MIGRATION_FREQ=${MIGRATION_FREQ:-100}
DATASET=${DATASET:-"$PROJ_ROOT/dataset/random-50-50.csv"}
TOPOLOGY=${TOPOLOGY:-0}

OUTPUT_DIR=${OUTPUT_DIR:-"$PROJ_ROOT/parallel/mpi_island/output"}
mkdir -p "$OUTPUT_DIR"

# Require DATASET env var — no fallback
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi

mpirun.actual -n 2 "$PROJ_ROOT/bin/gto_mpi_island" "$DATASET" $NUM_VARS $GLOBAL_POP_SIZE $MAX_ITERS $LB $UB $MIGRATION_FREQ $TOPOLOGY "$OUTPUT_DIR"

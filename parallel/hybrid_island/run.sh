#!/bin/bash
#PBS -N gto_hybrid_island
#PBS -o ./out
#PBS -e ./err
#PBS -l select=2:ncpus=2:mem=2gb
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -q short_cpuQ

module load mpich-3.2

# Defaults for parameters (override with env)
PROJ_ROOT=${PROJ_ROOT:-"$HOME/hpc_unitn"}

NUM_VARS=${NUM_VARS:-50}
POP_SIZE=${POP_SIZE:-50}
MAX_ITERS=${MAX_ITERS:-50000}
LB=${LB:--100}
UB=${UB:-100}
MIGRATION_FREQ=${MIGRATION_FREQ:-100}
DATASET=${DATASET:-"$PROJ_ROOT/dataset/random-50-50.csv"}
TOPOLOGY=${TOPOLOGY:-0}

# Hybrid runtime settings: set threads per rank
OMP_NUM_THREADS=${OMP_NUM_THREADS:-8}
OMP_NESTED=${OMP_NESTED:-TRUE}

CONFIG_NAME="run_${NUM_VARS}_${POP_SIZE}_${MAX_ITERS}_${LB}_${UB}_${MIGRATION_FREQ}_${TOPOLOGY}"

# directory for all outputs of this run
OUTPUT_DIR=${OUTPUT_DIR:-"$PROJ_ROOT/parallel/hybrid_island/output"}
CONFIG_DIR="$OUTPUT_DIR/$CONFIG_NAME"
mkdir -p "$CONFIG_DIR"
rm -rf "$CONFIG_DIR/*"

# DATASET is required (no fallback)
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi

mpirun.actual -n 2 "$PROJ_ROOT/bin/gto_hybrid_island" "$DATASET" $NUM_VARS $POP_SIZE $MAX_ITERS $LB $UB $MIGRATION_FREQ $TOPOLOGY "$CONFIG_DIR" $OMP_NUM_THREADS

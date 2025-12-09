#!/bin/bash
#PBS -N gto_hybrid_island
#PBS -o ./out
#PBS -e ./err
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -l place=scatter:excl
#PBS -q short_cpuQ

module load mpich-3.2

# Defaults for parameters (override with env)
PROJ_ROOT=${PROJ_ROOT:-"$HOME/hpc_unitn"}

NUM_VARS=${NUM_VARS:-100}
POP_SIZE=${POP_SIZE:-50}
MAX_ITERS=${MAX_ITERS:-50000}
LB=${LB:--100}
UB=${UB:-100}
MIGRATION_FREQ=${MIGRATION_FREQ:-100}
DATASET=${DATASET:-"$PROJ_ROOT/dataset/random-50-100.csv"}
TOPOLOGY=${TOPOLOGY:-0}

# Hybrid runtime settings: set threads per rank
OMP_NESTED=${OMP_NESTED:-TRUE}
OMP_NUM_THREADS=${OMP_NUM_THREADS:-8}

N_PROCESSORS=${N_PROCESSORS:-2}

CONFIG_NAME="run_pop${POP_SIZE}_cpus${N_PROCESSORS}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}"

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

mpirun.actual -n $N_PROCESSORS "$PROJ_ROOT/bin/gto_hybrid_island" "$DATASET" $NUM_VARS $POP_SIZE $LB $UB $MAX_ITERS $MIGRATION_FREQ $TOPOLOGY "$CONFIG_DIR"

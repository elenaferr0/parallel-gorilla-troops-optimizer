#!/bin/bash
# set max execution time
#PBS -l walltime=0:05:00

module load mpich-3.2

# Defaults for parameters (override with env)
PROJ_ROOT=${PROJ_ROOT:-"$HOME/hpc_unitn"}

NUM_VARS=${NUM_VARS:-100}
POP_SIZE=${POP_SIZE:-50}
MAX_ITERS=${MAX_ITERS:-50000}
LB=${LB:--100}
UB=${UB:-100}
DATASET=${DATASET:-"$PROJ_ROOT/dataset/random-50-100.csv"}
PLACE=${PLACE:-"pack"}

N_THREADS=${N_THREADS:-8}
N_PROCESSORS=${N_PROCESSORS:-2}

# Hybrid runtime settings: set threads per rank
OMP_NESTED=${OMP_NESTED:-TRUE}
OMP_NUM_THREADS=${OMP_NUM_THREADS:-8}
export OMP_PROC_BIND=true
export OMP_PLACES=cores

CONFIG_NAME="run_pop${POP_SIZE}_cpus${N_PROCESSORS}_threads${N_THREADS}_place${PLACE}"
# directory for all outputs of this run
OUTPUT_DIR=${OUTPUT_DIR:-"$PROJ_ROOT/parallel/hybrid_master_slave/output"}
CONFIG_DIR="$OUTPUT_DIR/$CONFIG_NAME"
mkdir -p "$CONFIG_DIR"
rm -rf "$CONFIG_DIR/*"

# DATASET is required (no fallback)
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi

mpirun.actual \
  -n $N_PROCESSORS \
  -env OMP_PROC_BIND $OMP_PROC_BIND \
  -env OMP_PLACES $OMP_PLACES \
  -env OMP_NESTED $OMP_NESTED \
  -env OMP_NUM_THREADS $N_THREADS \
  "$PROJ_ROOT/bin/gto_hybrid_master_slave" "$DATASET" $NUM_VARS $POP_SIZE $MAX_ITERS $LB $UB "$CONFIG_DIR"

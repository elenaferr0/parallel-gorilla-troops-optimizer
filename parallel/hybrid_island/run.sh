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
POP_SIZE=${POP_SIZE:-2}
MAX_ITERS=${MAX_ITERS:-100}
LB=${LB:--100}
UB=${UB:-100}
MIGRATION_FREQ=${MIGRATION_FREQ:-10}
TOPOLOGY=${TOPOLOGY:-0}

# Hybrid runtime settings: set MPI ranks and threads per rank
NUM_MPI_PROCS=${NUM_MPI_PROCS:-2}
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-2}
export OMP_PROC_BIND=${OMP_PROC_BIND:-spread}
export OMP_PLACES=${OMP_PLACES:-cores}

CONFIG_NAME="run_${NUM_VARS}_${POP_SIZE}_${MAX_ITERS}_${LB}_${UB}_${MIGRATION_FREQ}_${TOPOLOGY}"

# directory for all outputs of this run
OUTPUT_DIR=${OUTPUT_DIR:-"$PROJ_ROOT/parallel/hybrid_island/output"}
CONFIG_DIR="$OUTPUT_DIR/$CONFIG_NAME"
mkdir -p "$CONFIG_DIR"

# DATASET is required (no fallback)
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi

mpirun.actual -n $NUM_MPI_PROCS "$PROJ_ROOT/bin/gto_hybrid_island" "$DATASET" $NUM_VARS $POP_SIZE $MAX_ITERS $LB $UB $MIGRATION_FREQ $TOPOLOGY "$CONFIG_DIR"

#!/bin/bash
#PBS -N gto_serial
#PBS -o ./out
#PBS -e ./err
#PBS -l select=1:ncpus=1:mem=2gb
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -q short_cpuQ


# Defaults for variables
PROJ_ROOT=${PROJ_ROOT:-"$HOME/hpc_unitn"}

NUM_VARS=${NUM_VARS:-100}
POP_SIZE=${POP_SIZE:-64}
MAX_ITERS=${MAX_ITERS:-50000}
LB=${LB:--100}
UB=${UB:-100}
DATASET="${DATASET:-"$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"}"

# Resolve script directory (so the script can be run from anywhere)
BINARY="$PROJ_ROOT/bin/gto_serial"

CONFIG_NAME="run_${NUM_VARS}_${POP_SIZE}_${MAX_ITERS}_${LB}_${UB}_${MIGRATION_FREQ}_${TOPOLOGY}"

# directory for all outputs of this run
OUTPUT_DIR=${OUTPUT_DIR:-"$PROJ_ROOT/serial/output"}
CONFIG_DIR="$OUTPUT_DIR/$CONFIG_NAME"
mkdir -p "$CONFIG_DIR"
rm -rf "$CONFIG_DIR/*"

# Require DATASET env var — no fallback
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi
DATASET_PATH="$DATASET"

if [ ! -x "$BINARY" ]; then
  echo "Error: Binary '$BINARY' not found or not executable."
  exit 1
fi

# Run: dataset_path pop_size max_iter lower_bound upper_bound variables_no [output_dir]
exec "$BINARY" "$DATASET_PATH" $POP_SIZE $MAX_ITERS $LB $UB $NUM_VARS "$CONFIG_DIR"

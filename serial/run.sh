#!/bin/bash
#PBS -N gto_serial
#PBS -o ./out
#PBS -e ./err
#PBS -l select=1:ncpus=1:mem=2gb
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -q short_cpuQ

# Resolve script directory (so the script can be run from anywhere)
BINARY="$HOME/hpc_unitn/bin/gto_serial"

# Defaults for variables
POP_SIZE=${POP_SIZE:-50}
MAX_ITERS=${MAX_ITERS:-10000}
LOWER_BOUND=${LOWER_BOUND:--100}
UPPER_BOUND=${UPPER_BOUND:-100}
VARIABLES_NO=${VARIABLES_NO:-50}
DATASET="$HOME/hpc_unitn/dataset/random-50-50.csv"

# Directory to store additional outputs (per-job)
OUTPUT_DIR=${OUTPUT_DIR:-"$PWD/output"}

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

# Ensure output directory exists
mkdir -p "$OUTPUT_DIR"

# Run: dataset_path pop_size max_iter lower_bound upper_bound variables_no
# Redirect stdout/stderr also into files inside $OUTPUT_DIR (in addition to PBS -o/-e)
exec "$BINARY" "$DATASET_PATH" $POP_SIZE $MAX_ITERS $LOWER_BOUND $UPPER_BOUND $VARIABLES_NO > "$OUTPUT_DIR/serial.out" 2> "$OUTPUT_DIR/serial.err"

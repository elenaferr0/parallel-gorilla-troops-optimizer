#!/bin/bash
#PBS -N gto_mpi_island
#PBS -o ./out        # job-level stdout (PBS writes the job's stdout here)
#PBS -e ./err        # job-level stderr (PBS writes the job's stderr here)
#PBS -l select=2:ncpus=1:mem=2gb
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -q short_cpuQ

module load mpich-3.2

# Defaults (can be overridden via env vars)
GLOBAL_POP_SIZE=${GLOBAL_POP_SIZE:-50}
MAX_ITERS=${MAX_ITERS:-10000}
LB=${LB:- -100}
UB=${UB:-100}
MIGRATION_FREQ=${MIGRATION_FREQ:-100}
DATASET=${DATASET:-"$HOME/hpc_unitn/dataset/random-50-50.csv"}
TOPOLOGY=${TOPOLOGY:-0}

# Number of MPI ranks to run (can be overridden)
NPROCS=${NPROCS:-2}
# Directory where per-rank stdout/stderr will be written
OUTPUT_DIR=${OUTPUT_DIR:-"$PWD/output"}

# Require DATASET env var — no fallback
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi

# Create output directory for per-rank logs
mkdir -p "$OUTPUT_DIR"

# NOTE: PBS's -o/-e are for the entire job (single files). To get a separate stdout/stderr
# per MPI rank we wrap the executable with a small shell snippet that detects common
# MPI rank environment variables (PMI_RANK, PMIX_RANK, OMPI_COMM_WORLD_RANK, SLURM_PROCID)
# and redirects each process's stdout/stderr into "$OUTPUT_DIR"/rank_<rank>.out / .err.

mpirun.actual -n "$NPROCS" bash -lc '
RANK=${PMI_RANK:-${PMIX_RANK:-${OMPI_COMM_WORLD_RANK:-${SLURM_PROCID:-unknown}}}}
if [ "$RANK" = "unknown" ]; then
  # fallback to hostname if no rank env var is available
  RANK=$(hostname)
fi
# exec the program; outer variables (paths/args) are expanded by the outer shell so they
# become literal values in this command. The ${RANK} in the filenames is expanded by this inner shell.
exec "$HOME/hpc_unitn/bin/gto_mpi_island" "$DATASET" $GLOBAL_POP_SIZE $MAX_ITERS $LB $UB $MIGRATION_FREQ $TOPOLOGY > "$OUTPUT_DIR"/rank_"$RANK".out 2> "$OUTPUT_DIR"/rank_"$RANK".err
'

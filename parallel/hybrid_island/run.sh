#!/bin/bash
#PBS -N gto_hybrid_island
#PBS -o ./out
#PBS -e ./err
# Request 2 nodes with 2 CPUs each (hybrid: MPI ranks * threads per rank)
#PBS -l select=2:ncpus=2:mem=2gb
# set max execution time
#PBS -l walltime=0:05:00
# set the queue
#PBS -q short_cpuQ

module load mpich-3.2

# Defaults for parameters (override with env)
GLOBAL_POP_SIZE=${GLOBAL_POP_SIZE:-2}
MAX_ITERS=${MAX_ITERS:-100}
LB=${LB:- -100}
UB=${UB:-100}
MIGRATION_FREQ=${MIGRATION_FREQ:-10}
TOPOLOGY=${TOPOLOGY:-0}

# Hybrid runtime settings: set MPI ranks and threads per rank
NUM_MPI_PROCS=${NUM_MPI_PROCS:-2}
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-2}
export OMP_PROC_BIND=${OMP_PROC_BIND:-spread}
export OMP_PLACES=${OMP_PLACES:-cores}

# Directory where per-rank stdout/stderr will be written
OUTPUT_DIR=${OUTPUT_DIR:-"$PWD/output"}
mkdir -p "$OUTPUT_DIR"

# DATASET is required (no fallback)
if [ -z "$DATASET" ]; then
  echo "Error: DATASET environment variable must be set to the dataset CSV path."
  exit 1
fi

mpirun -n $NUM_MPI_PROCS -env OMP_NUM_THREADS $OMP_NUM_THREADS -env OMP_PROC_BIND $OMP_PROC_BIND -env OMP_PLACES $OMP_PLACES bash -lc '
RANK=${PMI_RANK:-${PMIX_RANK:-${OMPI_COMM_WORLD_RANK:-${SLURM_PROCID:-unknown}}}}
if [ "$RANK" = "unknown" ]; then
  RANK=$(hostname)
fi
exec "$LOCAL_WORKSPACE_FOLDER/bin/gto_hybrid_island" "$DATASET" $GLOBAL_POP_SIZE $MAX_ITERS $LB $UB $MIGRATION_FREQ $TOPOLOGY > "$OUTPUT_DIR"/rank_"$RANK".out 2> "$OUTPUT_DIR"/rank_"$RANK".err
'

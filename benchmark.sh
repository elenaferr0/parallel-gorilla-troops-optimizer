#!/bin/bash

PROJ_ROOT="$HOME/hpc_unitn"
PROJECTS=(
  "$PROJ_ROOT/serial"
#  "$PROJ_ROOT/parallel/mpi_island"
#  "$PROJ_ROOT/parallel/mpi_master_slave"
#  "$PROJ_ROOT/parallel/hybrid_island"
)

# constants for all runs
MAX_ITERS=50000
LB=-100
UB=100
NUM_VARS=100

POP_SIZES=(128 256)
#POP_SIZES=(128 256 512)

# Iterate over each project and each population size
for PROJECT in "${PROJECTS[@]}"; do
  for POP_SIZE in "${POP_SIZES[@]}"; do
    DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
    MIGRATION_FREQ=100
    TOPOLOGY=0

    cd "$PROJECT" && qsub -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY ./run.sh
    echo "Submitted job for project: $PROJECT with population size: $POP_SIZE"
  done
done

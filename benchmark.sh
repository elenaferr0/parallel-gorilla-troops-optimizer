#!/bin/bash

# Parse command-line options
PROJECT_FILTER=""
while getopts "p:" opt; do
  case $opt in
    p) PROJECT_FILTER="$OPTARG" ;;
    \?) echo "Usage: $0 [-p project]" >&2; exit 1 ;;
  esac
done
shift $((OPTIND-1))

PROJ_ROOT="$HOME/hpc_unitn"
PROJECTS=(
  "$PROJ_ROOT/serial"
  "$PROJ_ROOT/parallel/mpi_island"
  "$PROJ_ROOT/parallel/mpi_master_slave"
  "$PROJ_ROOT/parallel/hybrid_island"
  "$PROJ_ROOT/parallel/hybrid_master_slave"
)

# Filter by project name if specified
if [ -n "$PROJECT_FILTER" ]; then
  FILTERED_PROJECTS=()
  for PROJECT in "${PROJECTS[@]}"; do
    DIR_NAME=$(basename "$PROJECT")
    if [ "$DIR_NAME" = "$PROJECT_FILTER" ]; then
      FILTERED_PROJECTS+=("$PROJECT")
    fi
  done
  PROJECTS=("${FILTERED_PROJECTS[@]}")
  if [ ${#PROJECTS[@]} -eq 0 ]; then
    echo "No project found matching '$PROJECT_FILTER'"
    exit 1
  fi
fi

# constants for all runs
MAX_ITERS=50000
LB=-100
UB=100
NUM_VARS=100

# varying parameters for all runs
POP_SIZES=(128 256 512)

# project-specific parameters
# mpi_island, hybrid_island:
MIGRATION_FREQ=100
TOPOLOGIES=(0 1)

# hybrid_island:
#OMP_NUM_THREADS_COUNT=(8 16 32 64)
OMP_NUM_THREADS_COUNT=(8 16)

# mpi_island, mpi_master_slave, hybrid_island:
N_PROCESSORS=(1 2 4 8 16 32 64)

# Function to set walltime and queue based on POP_SIZE
set_walltime_and_queue() {
    local pop_size=$1
    if [ "$pop_size" -eq 512 ]; then
        walltime="10:00:00"
        queue="long_cpuQ"
    else
        walltime="05:00:00"
        queue="short_cpuQ"
    fi
}

# clean previous builds and outputs (silently)
make clean-all > /dev/null
make clean-outputs > /dev/null

# build projects
for PROJECT in "${PROJECTS[@]}"; do
  make -C "$PROJECT" clean > /dev/null
  make -C "$PROJECT" > /dev/null || { echo "Build failed for $PROJECT"; exit 1; }
done

# Submit jobs for serial project
for POP_SIZE in "${POP_SIZES[@]}"; do
  DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
  set_walltime_and_queue "$POP_SIZE"
  cd "$PROJ_ROOT/serial" && qsub \
    -l select=1:ncpus=1:mem=4gb \
    -l walltime=${walltime} -q ${queue} \
    -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET" \
    ./run.sh
  echo "Submitted job for project: serial with population size: $POP_SIZE"
done

# Submit jobs for mpi_island project
for POP_SIZE in "${POP_SIZES[@]}"; do
  set_walltime_and_queue "$POP_SIZE"
  for TOPOLOGY in "${TOPOLOGIES[@]}"; do
    for N_PROCESSOR in "${N_PROCESSORS[@]}"; do
      DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
      mem=$((4 * N_PROCESSOR))gb
      cd "$PROJ_ROOT/parallel/mpi_island" && qsub \
        -l select=$N_PROCESSOR:ncpus=1:mem=$mem \
        -l walltime=${walltime} -q ${queue} \
        -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,N_PROCESSORS=$N_PROCESSOR \
        ./run.sh
      echo "Submitted job for project: mpi_island with population size: $POP_SIZE, topology: $TOPOLOGY, N_PROCESSORS: $N_PROCESSOR"
    done
  done
done

# Submit jobs for mpi_master_slave project
for POP_SIZE in "${POP_SIZES[@]}"; do
  set_walltime_and_queue "$POP_SIZE"
  for N_PROCESSOR in "${N_PROCESSORS[@]}"; do
    DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
    mem=$((4 * N_PROCESSOR))gb
    cd "$PROJ_ROOT/parallel/mpi_master_slave" && qsub \
      -l select=$N_PROCESSOR:ncpus=1:mem=$mem \
      -l walltime=${walltime} -q ${queue} \
      -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",N_PROCESSORS=$N_PROCESSOR \
      ./run.sh
    echo "Submitted job for project: mpi_master_slave with population size: $POP_SIZE, N_PROCESSORS: $N_PROCESSOR"
  done
done

# Submit jobs for hybrid_island project
for POP_SIZE in "${POP_SIZES[@]}"; do
  set_walltime_and_queue "$POP_SIZE"
  for TOPOLOGY in "${TOPOLOGIES[@]}"; do
    for OMP_NUM_THREADS in "${OMP_NUM_THREADS_COUNT[@]}"; do
      for N_PROCESSOR in "${N_PROCESSORS[@]}"; do
        DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
        total_cpus=$((N_PROCESSOR * OMP_NUM_THREADS))
        mem=$((4 * total_cpus))gb
        cd "$PROJ_ROOT/parallel/hybrid_island" && qsub \
          -l select=$N_PROCESSOR:ncpus=$OMP_NUM_THREADS:mem=$mem \
          -l walltime=${walltime} -q ${queue} \
          -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,OMP_NUM_THREADS=$OMP_NUM_THREADS,N_PROCESSORS=$N_PROCESSOR \
          ./run.sh
        echo "Submitted job for project: hybrid_island with population size: $POP_SIZE, topology: $TOPOLOGY, OMP_NUM_THREADS: $OMP_NUM_THREADS, N_PROCESSORS: $N_PROCESSOR"
      done
    done
  done
done

# Submit jobs for hybrid_master_slave project
for POP_SIZE in "${POP_SIZES[@]}"; do
  set_walltime_and_queue "$POP_SIZE"
  for OMP_NUM_THREADS in "${OMP_NUM_THREADS_COUNT[@]}"; do
    for N_PROCESSOR in "${N_PROCESSORS[@]}"; do
      DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
      total_cpus=$((N_PROCESSOR * OMP_NUM_THREADS))
      mem=$((4 * total_cpus))gb
      cd "$PROJ_ROOT/parallel/hybrid_master_slave" && qsub \
        -l select=$N_PROCESSOR:ncpus=$OMP_NUM_THREADS:mem=$mem \
        -l walltime=${walltime} -q ${queue} \
        -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",OMP_NUM_THREADS=$OMP_NUM_THREADS,N_PROCESSORS=$N_PROCESSOR \
        ./run.sh
      echo "Submitted job for project: hybrid_master_slave with population size: $POP_SIZE, OMP_NUM_THREADS: $OMP_NUM_THREADS, N_PROCESSORS: $N_PROCESSOR"
    done
  done
done

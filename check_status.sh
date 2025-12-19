#!/bin/bash

PROJ_ROOT="$HOME/hpc_unitn"

# constants for all runs
MAX_ITERS=50000
LB=-100
UB=100
NUM_VARS=100

# varying parameters for all runs
POP_SIZES=(256 512 1024)

# project-specific parameters
# mpi_island, hybrid_island:
MIGRATION_FREQ=100
TOPOLOGIES=(0 1)

# mpi_island, hybrid_island:
N_PROCESSORS_I=(1 2 4 8 16 32 64)

# mpi_master_slave, hybrid_master_slave:
N_PROCESSORS_MS=(2 4 8 16 32 64 128)

# Hybrid configurations: pairs of (MPI ranks, OMP threads)
HYBRID_CONFIGS=("2 32" "4 16" "8 8" "16 4" "32 2" "64 1")

PLACEMENTS=("pack" "scatter")

# Color definitions
RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'  # No Color

# Disable colors if not outputting to a terminal
if [ ! -t 1 ]; then
  RED=''
  YELLOW=''
  CYAN=''
  NC=''
fi

# Parse command-line options
PROJECT_FILTER=""
while getopts "p:" opt; do
  case $opt in
    p) PROJECT_FILTER="$OPTARG" ;;
    \?) echo "Usage: $0 [-p project]" >&2; exit 1 ;;
  esac
done
shift $((OPTIND-1))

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
    if [[ "$DIR_NAME" == *"$PROJECT_FILTER"* ]]; then
      FILTERED_PROJECTs+=("$PROJECT")
    fi
  done
  PROJECTS=("${FILTERED_PROJECTS[@]}")
  if [ ${#PROJECTS[@]} -eq 0 ]; then
    echo "No project found matching '$PROJECT_FILTER'"
    exit 1
  fi
fi

for PROJECT in "${PROJECTS[@]}"; do
  DIR_NAME=$(basename "$PROJECT")
  if [[ "$DIR_NAME" == "serial" ]]; then
    echo "Checking serial:"
    for POP_SIZE in "${POP_SIZES[@]}"; do
      run_dir="$PROJ_ROOT/serial/output/run_pop${POP_SIZE}"
      if [ ! -d "$run_dir" ]; then
        echo "${YELLOW}Missing: serial pop $POP_SIZE${NC}"
      else
        err_file="$run_dir/err"
        if [ -f "$err_file" ] && [ -s "$err_file" ]; then
          echo "${RED}Error: serial pop $POP_SIZE${NC}"
        fi
        if ! ls "$run_dir"/exec_timings* 1> /dev/null 2>&1; then
          echo "${CYAN}Missing timings: serial pop $POP_SIZE${NC}"
        fi
      fi
    done
  elif [[ "$DIR_NAME" == "mpi_island" ]]; then
    echo "Checking mpi_island:"
    for POP_SIZE in "${POP_SIZES[@]}"; do
      for TOPOLOGY in "${TOPOLOGIES[@]}"; do
        for PLACE in "${PLACEMENTS[@]}"; do
          for N_PROCESSOR in "${N_PROCESSORS_I[@]}"; do
            run_dir="$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}"
            if [ ! -d "$run_dir" ]; then
              echo "${YELLOW}Missing: mpi_island pop $POP_SIZE top $TOPOLOGY cpus $N_PROCESSOR place $PLACE${NC}"
            else
              err_file="$run_dir/err"
              if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                echo "${RED}Error: mpi_island pop $POP_SIZE top $TOPOLOGY cpus $N_PROCESSOR place $PLACE${NC}"
              fi
              if ! ls "$run_dir"/exec_timings* 1> /dev/null 2>&1; then
                echo "${CYAN}Missing timings: mpi_island pop $POP_SIZE top $TOPOLOGY cpus $N_PROCESSOR place $PLACE${NC}"
              fi
            fi
          done
        done
      done
    done
  elif [[ "$DIR_NAME" == "mpi_master_slave" ]]; then
    echo "Checking mpi_master_slave:"
    for POP_SIZE in "${POP_SIZES[@]}"; do
      for PLACE in "${PLACEMENTS[@]}"; do
        for N_PROCESSOR in "${N_PROCESSORS_MS[@]}"; do
          if [ "$N_PROCESSOR" -eq 128 ] && [ "$PLACE" = "pack" ]; then
            continue
          fi
          run_dir="$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}"
          if [ ! -d "$run_dir" ]; then
            echo "${YELLOW}Missing: mpi_master_slave pop $POP_SIZE cpus $N_PROCESSOR place $PLACE${NC}"
          else
            err_file="$run_dir/err"
            if [ -f "$err_file" ] && [ -s "$err_file" ]; then
              echo "${RED}Error: mpi_master_slave pop $POP_SIZE cpus $N_PROCESSOR place $PLACE${NC}"
            fi
            if ! ls "$run_dir"/exec_timings* 1> /dev/null 2>&1; then
              echo "${CYAN}Missing timings: mpi_master_slave pop $POP_SIZE cpus $N_PROCESSOR place $PLACE${NC}"
            fi
          fi
        done
      done
    done
  elif [[ "$DIR_NAME" == "hybrid_island" ]]; then
    echo "Checking hybrid_island:"
    for POP_SIZE in "${POP_SIZES[@]}"; do
      for TOPOLOGY in "${TOPOLOGIES[@]}"; do
        for PLACE in "${PLACEMENTS[@]}"; do
          for config in "${HYBRID_CONFIGS[@]}"; do
            IFS=' ' read -r N_PROCESSOR N_THREADS <<< "$config"
            run_dir="$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${N_THREADS}_top${TOPOLOGY}_place${PLACE}"
            if [ ! -d "$run_dir" ]; then
              echo "${YELLOW}Missing: hybrid_island pop $POP_SIZE top $TOPOLOGY threads $N_THREADS cpus $N_PROCESSOR place $PLACE${NC}"
            else
              err_file="$run_dir/err"
              if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                echo "${RED}Error: hybrid_island pop $POP_SIZE top $TOPOLOGY threads $N_THREADS cpus $N_PROCESSOR place $PLACE${NC}"
              fi
              if ! ls "$run_dir"/exec_timings* 1> /dev/null 2>&1; then
                echo "${CYAN}Missing timings: hybrid_island pop $POP_SIZE top $TOPOLOGY threads $N_THREADS cpus $N_PROCESSOR place $PLACE${NC}"
              fi
            fi
          done
        done
      done
    done
  elif [[ "$DIR_NAME" == "hybrid_master_slave" ]]; then
    echo "Checking hybrid_master_slave:"
    for POP_SIZE in "${POP_SIZES[@]}"; do
      for PLACE in "${PLACEMENTS[@]}"; do
        for config in "${HYBRID_CONFIGS[@]}"; do
          IFS=' ' read -r N_PROCESSOR N_THREADS <<< "$config"
          run_dir="$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${N_THREADS}_place${PLACE}"
          if [ ! -d "$run_dir" ]; then
            echo "${YELLOW}Missing: hybrid_master_slave pop $POP_SIZE threads $N_THREADS cpus $N_PROCESSOR place $PLACE${NC}"
          else
            err_file="$run_dir/err"
            if [ -f "$err_file" ] && [ -s "$err_file" ]; then
              echo "${RED}Error: hybrid_master_slave pop $POP_SIZE threads $N_THREADS cpus $N_PROCESSOR place $PLACE${NC}"
            fi
            if ! ls "$run_dir"/exec_timings* 1> /dev/null 2>&1; then
              echo "${CYAN}Missing timings: hybrid_master_slave pop $POP_SIZE threads $N_THREADS cpus $N_PROCESSOR place $PLACE${NC}"
            fi
          fi
        done
      done
    done
  fi
done

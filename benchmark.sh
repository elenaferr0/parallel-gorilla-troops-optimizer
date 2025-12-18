#!/bin/bash

# Parse command-line options
PROJECT_FILTER=""
SKIP_EXISTING=false
DRY_RUN=false
while getopts "p:sd" opt; do
  case $opt in
    p) PROJECT_FILTER="$OPTARG" ;;
    s) SKIP_EXISTING=true ;;
    d) DRY_RUN=true ;;
    \?) echo "Usage: $0 [-p project] [-s] [-d]" >&2; exit 1 ;;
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
    if [[ "$DIR_NAME" == *"$PROJECT_FILTER"* ]]; then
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

# Function to set walltime and queue based on POP_SIZE
set_walltime_and_queue() {
    local pop_size=$1
    if [ "$pop_size" -eq 256 ]; then
        walltime="00:10:00"
    else
        walltime="00:20:00"
    fi
    queue="short_HPC4DS"
}

# clean previous builds and outputs (silently)
#make clean-all > /dev/null
#make clean-outputs > /dev/null

# build projects
for PROJECT in "${PROJECTS[@]}"; do
  make -C "$PROJECT" clean > /dev/null
  make -C "$PROJECT" > /dev/null || { echo "Build failed for $PROJECT"; exit 1; }
done

# Submit jobs for serial project
if [[ " ${PROJECTS[@]} " =~ " $PROJ_ROOT/serial " ]]; then
  for POP_SIZE in "${POP_SIZES[@]}"; do
    set_walltime_and_queue "$POP_SIZE"
    for PLACE in "${PLACEMENTS[@]}"; do
      DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
      if [ "$SKIP_EXISTING" = true ]; then
        run_dir="run_pop${POP_SIZE}_place${PLACE}"
        if [ -d "$PROJ_ROOT/serial/output/$run_dir" ]; then
          echo "Skipping existing job for project: serial with population size: $POP_SIZE, PLACE: $PLACE"
          continue
        fi
      fi
      mkdir -p "$PROJ_ROOT/serial/output/run_pop${POP_SIZE}_place${PLACE}"
      if [ "$DRY_RUN" = true ]; then
        echo "Dry run: cd \"$PROJ_ROOT/serial\" && qsub -N \"serial_pop${POP_SIZE}_place${PLACE}\" -l select=1:ncpus=1:mem=2gb -l walltime=${walltime} -q ${queue} -l place=${PLACE}:excl -o \"$PROJ_ROOT/serial/output/run_pop${POP_SIZE}_place${PLACE}/out\" -e \"$PROJ_ROOT/serial/output/run_pop${POP_SIZE}_place${PLACE}/err\" -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",PLACE=$PLACE ./run.sh"
      else
        cd "$PROJ_ROOT/serial" && qsub \
          -N "serial_pop${POP_SIZE}_place${PLACE}" \
          -l select=1:ncpus=1:mem=2gb \
          -l walltime=${walltime} -q ${queue} \
          -l place=${PLACE}:excl \
          -o "$PROJ_ROOT/serial/output/run_pop${POP_SIZE}_place${PLACE}/out" \
          -e "$PROJ_ROOT/serial/output/run_pop${POP_SIZE}_place${PLACE}/err" \
          -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",PLACE=$PLACE \
          ./run.sh
        echo "Submitted job for project: serial with population size: $POP_SIZE, PLACE: $PLACE"
      fi
    done
  done
fi

# Submit jobs for mpi_island project
if [[ " ${PROJECTS[@]} " =~ " $PROJ_ROOT/parallel/mpi_island " ]]; then
  for POP_SIZE in "${POP_SIZES[@]}"; do
    set_walltime_and_queue "$POP_SIZE"
    for TOPOLOGY in "${TOPOLOGIES[@]}"; do
      for PLACE in "${PLACEMENTS[@]}"; do
        for N_PROCESSOR in "${N_PROCESSORS_I[@]}"; do
          DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
          if [ "$SKIP_EXISTING" = true ]; then
            run_dir="run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}"
            if [ -d "$PROJ_ROOT/parallel/mpi_island/output/$run_dir" ]; then
              echo "Skipping existing job for project: mpi_island with population size: $POP_SIZE, topology: $TOPOLOGY, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
              continue
            fi
          fi
          if [ "$N_PROCESSOR" -eq 64 ]; then
            SELECT="select=3:ncpus=28:mpiprocs=28:mem=1gb"
          elif [ "$N_PROCESSOR" -eq 32 ]; then
            SELECT="select=2:ncpus=28:mpiprocs=16:mem=2gb"
          else
            SELECT="select=1:ncpus=$N_PROCESSOR:mpiprocs=$N_PROCESSOR:mem=2gb"
          fi
          mkdir -p "$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}"
          if [ "$DRY_RUN" = true ]; then
            echo "Dry run: cd \"$PROJ_ROOT/parallel/mpi_island\" && qsub -N \"mpi_island_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}\" -l $SELECT -l walltime=${walltime} -q ${queue} -l place=${PLACE}:excl -o \"$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}/out\" -e \"$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}/err\" -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,N_PROCESSORS=$N_PROCESSOR ./run.sh"
          else
            cd "$PROJ_ROOT/parallel/mpi_island" && qsub \
              -N "mpi_island_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}" \
              -l $SELECT \
              -l walltime=${walltime} -q ${queue} \
              -l place=${PLACE}:excl \
              -o "$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}/out" \
              -e "$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}/err" \
              -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,N_PROCESSORS=$N_PROCESSOR \
              ./run.sh
            echo "Submitted job for project: mpi_island with population size: $POP_SIZE, topology: $TOPOLOGY, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
          fi
        done
      done
    done
done
fi

# Submit jobs for mpi_master_slave project
if [[ " ${PROJECTS[@]} " =~ " $PROJ_ROOT/parallel/mpi_master_slave " ]]; then
  for POP_SIZE in "${POP_SIZES[@]}"; do
    set_walltime_and_queue "$POP_SIZE"
    for PLACE in "${PLACEMENTS[@]}"; do
      for N_PROCESSOR in "${N_PROCESSORS_MS[@]}"; do
        if [ "$N_PROCESSOR" -eq 128 ] && [ "$PLACE" = "pack" ]; then
          continue
        fi
        DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
        if [ "$SKIP_EXISTING" = true ]; then
          run_dir="run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}"
          if [ -d "$PROJ_ROOT/parallel/mpi_master_slave/output/$run_dir" ]; then
            echo "Skipping existing job for project: mpi_master_slave with population size: $POP_SIZE, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
            continue
          fi
        fi
        if [ "$N_PROCESSOR" -eq 64 ]; then
          SELECT="select=3:ncpus=28:mpiprocs=28:mem=1gb"
        elif [ "$N_PROCESSOR" -eq 128 ]; then
          SELECT="select=5:ncpus=28:mpiprocs=28:mem=1gb"
        elif [ "$N_PROCESSOR" -eq 32 ]; then
          SELECT="select=2:ncpus=28:mpiprocs=16:mem=2gb"
        else
          SELECT="select=1:ncpus=$N_PROCESSOR:mpiprocs=$N_PROCESSOR:mem=2gb"
        fi
        mkdir -p "$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}"
        if [ "$DRY_RUN" = true ]; then
          echo "Dry run: cd \"$PROJ_ROOT/parallel/mpi_master_slave\" && qsub -N \"mpi_master_slave_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}\" -l $SELECT -l walltime=${walltime} -q ${queue} -l place=${PLACE}:excl -o \"$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}/out\" -e \"$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}/err\" -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",N_PROCESSORS=$N_PROCESSOR ./run.sh"
        else
          cd "$PROJ_ROOT/parallel/mpi_master_slave" && qsub \
            -N "mpi_master_slave_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}" \
            -l $SELECT \
            -l walltime=${walltime} -q ${queue} \
            -l place=${PLACE}:excl \
            -o "$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}/out" \
            -e "$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}/err" \
            -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",N_PROCESSORS=$N_PROCESSOR \
            ./run.sh
          echo "Submitted job for project: mpi_master_slave with population size: $POP_SIZE, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
        fi
      done
    done
  done
fi

# Submit jobs for hybrid_island project
if [[ " ${PROJECTS[@]} " =~ " $PROJ_ROOT/parallel/hybrid_island " ]]; then
  for POP_SIZE in "${POP_SIZES[@]}"; do
    if [ "$POP_SIZE" -eq 256 ]; then
        walltime="00:40:00"
    else
        walltime="01:00:00"
    fi
    for TOPOLOGY in "${TOPOLOGIES[@]}"; do
      for PLACE in "${PLACEMENTS[@]}"; do
        for config in "${HYBRID_CONFIGS[@]}"; do
          IFS=' ' read -r N_PROCESSOR OMP_NUM_THREADS <<< "$config"
          DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
          if [ "$SKIP_EXISTING" = true ]; then
            run_dir="run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}"
            if [ -d "$PROJ_ROOT/parallel/hybrid_island/output/$run_dir" ]; then
              echo "Skipping existing job for project: hybrid_island with population size: $POP_SIZE, topology: $TOPOLOGY, OMP_NUM_THREADS: $OMP_NUM_THREADS, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
              continue
            fi
          fi
          total_mpi_ranks=$N_PROCESSOR
          total_cpus_needed=$((N_PROCESSOR * OMP_NUM_THREADS))
          CORES_PER_NODE=28
          num_nodes=$(( (total_cpus_needed + CORES_PER_NODE - 1) / CORES_PER_NODE ))
          mpi_ranks_per_node=$(( CORES_PER_NODE / OMP_NUM_THREADS ))
          if [ "$mpi_ranks_per_node" -lt 1 ]; then
            mpi_ranks_per_node=1
          fi
          if [ "$num_nodes" -eq 1 ]; then
            mpi_ranks_per_node=$total_mpi_ranks
          fi
          SELECT="select=${num_nodes}:ncpus=${CORES_PER_NODE}:mpiprocs=${mpi_ranks_per_node}:mem=2gb"
          mkdir -p "$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}"
          if [ "$DRY_RUN" = true ]; then
            echo "Dry run: cd \"$PROJ_ROOT/parallel/hybrid_island\" && qsub -N \"hybrid_island_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}\" -l $SELECT -l walltime=${walltime} -q ${queue} -l place=${PLACE}:excl -o \"$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}/out\" -e \"$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}/err\" -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,OMP_NUM_THREADS=$OMP_NUM_THREADS,N_PROCESSORS=$N_PROCESSOR ./run.sh"
          else
            export OMP_NUM_THREADS=$OMP_NUM_THREADS
            cd "$PROJ_ROOT/parallel/hybrid_island" && qsub \
              -N "hybrid_island_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}" \
              -l $SELECT \
              -l walltime=${walltime} \
               -q "short_HPC4DS" \
              -l place=${PLACE}:excl \
              -o "$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}/out" \
              -e "$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}/err" \
              -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",MIGRATION_FREQ=$MIGRATION_FREQ,TOPOLOGY=$TOPOLOGY,OMP_NUM_THREADS=$OMP_NUM_THREADS,N_PROCESSORS=$N_PROCESSOR \
              ./run.sh
            echo "Submitted job for project: hybrid_island with population size: $POP_SIZE, topology: $TOPOLOGY, OMP_NUM_THREADS: $OMP_NUM_THREADS, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
          fi
        done
      done
    done
  done
fi

# Submit jobs for hybrid_master_slave project
if [[ " ${PROJECTS[@]} " =~ " $PROJ_ROOT/parallel/hybrid_master_slave " ]]; then
  for POP_SIZE in "${POP_SIZES[@]}"; do
    if [ "$POP_SIZE" -eq 256 ]; then
        walltime="00:40:00"
    else
        walltime="01:00:00"
    fi
    for PLACE in "${PLACEMENTS[@]}"; do
      for config in "${HYBRID_CONFIGS[@]}"; do
        IFS=' ' read -r N_PROCESSOR OMP_NUM_THREADS <<< "$config"
        DATASET="$PROJ_ROOT/dataset/random-$POP_SIZE-$NUM_VARS.csv"
        if [ "$SKIP_EXISTING" = true ]; then
          run_dir="run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}"
          if [ -d "$PROJ_ROOT/parallel/hybrid_master_slave/output/$run_dir" ]; then
            echo "Skipping existing job for project: hybrid_master_slave with population size: $POP_SIZE, OMP_NUM_THREADS: $OMP_NUM_THREADS, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
            continue
          fi
        fi
        total_mpi_ranks=$N_PROCESSOR
        total_cpus_needed=$((N_PROCESSOR * OMP_NUM_THREADS))

        # Assume 28 cores per node
        CORES_PER_NODE=28
        num_nodes=$(( (total_cpus_needed + CORES_PER_NODE - 1) / CORES_PER_NODE ))

        mpi_ranks_per_node=$(( CORES_PER_NODE / OMP_NUM_THREADS ))
        if [ "$mpi_ranks_per_node" -lt 1 ]; then
          mpi_ranks_per_node=1
        fi
        if [ "$num_nodes" -eq 1 ]; then
          mpi_ranks_per_node=$total_mpi_ranks
        fi
        SELECT="select=${num_nodes}:ncpus=${CORES_PER_NODE}:mpiprocs=${mpi_ranks_per_node}:mem=2gb"
        mkdir -p "$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}"
        if [ "$DRY_RUN" = true ]; then
          echo "Dry run: cd \"$PROJ_ROOT/parallel/hybrid_master_slave\" && qsub -N \"hybrid_master_slave_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}\" -l $SELECT -l walltime=${walltime} -q ${queue} -l place=${PLACE}:excl -o \"$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}/out\" -e \"$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}/err\" -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET=\"$DATASET\",OMP_NUM_THREADS=$OMP_NUM_THREADS,N_PROCESSORS=$N_PROCESSOR ./run.sh"
        else
          export OMP_NUM_THREADS=$OMP_NUM_THREADS
          cd "$PROJ_ROOT/parallel/hybrid_master_slave" && qsub \
            -N "hybrid_master_slave_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}" \
            -l $SELECT \
            -l walltime=${walltime} \
            -q "short_HPC4DS" \
            -l place=${PLACE}:excl \
            -o "$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}/out" \
            -e "$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}/err" \
            -v NUM_VARS=$NUM_VARS,POP_SIZE=$POP_SIZE,MAX_ITERS=$MAX_ITERS,LB=$LB,UB=$UB,DATASET="$DATASET",OMP_NUM_THREADS=$OMP_NUM_THREADS,N_PROCESSORS=$N_PROCESSOR \
            ./run.sh
          echo "Submitted job for project: hybrid_master_slave with population size: $POP_SIZE, OMP_NUM_THREADS: $OMP_NUM_THREADS, N_PROCESSORS: $N_PROCESSOR, PLACE: $PLACE"
        fi
      done
    done
  done
fi

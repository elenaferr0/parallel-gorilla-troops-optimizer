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

echo "Checking serial:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for PLACE in "${PLACEMENTS[@]}"; do
        run_dir="$PROJ_ROOT/serial/output/run_pop${POP_SIZE}_place${PLACE}"
            if [ ! -d "$run_dir" ]; then
                echo "Missing: serial pop $POP_SIZE place $PLACE"
            else
                err_file="$run_dir/err"
                if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                    echo "Error: serial pop $POP_SIZE place $PLACE"
                fi
            fi
    done
done

echo "Checking mpi_island:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for TOPOLOGY in "${TOPOLOGIES[@]}"; do
        for PLACE in "${PLACEMENTS[@]}"; do
            for N_PROCESSOR in "${N_PROCESSORS_I[@]}"; do
                run_dir="$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}_place${PLACE}"
                    if [ ! -d "$run_dir" ]; then
                        echo "Missing: mpi_island pop $POP_SIZE top $TOPOLOGY cpus $N_PROCESSOR place $PLACE"
                    else
                        err_file="$run_dir/err"
                        if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                            echo "Error: mpi_island pop $POP_SIZE top $TOPOLOGY cpus $N_PROCESSOR place $PLACE"
                        fi
                    fi
            done
        done
    done
done

echo "Checking mpi_master_slave:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for PLACE in "${PLACEMENTS[@]}"; do
        for N_PROCESSOR in "${N_PROCESSORS_MS[@]}"; do
            if [ "$N_PROCESSOR" -eq 128 ] && [ "$PLACE" = "pack" ]; then
                continue
            fi
            run_dir="$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_place${PLACE}"
                if [ ! -d "$run_dir" ]; then
                    echo "Missing: mpi_master_slave pop $POP_SIZE cpus $N_PROCESSOR place $PLACE"
                else
                    err_file="$run_dir/err"
                    if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                        echo "Error: mpi_master_slave pop $POP_SIZE cpus $N_PROCESSOR place $PLACE"
                    fi
                fi
        done
    done
done

echo "Checking hybrid_island:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for TOPOLOGY in "${TOPOLOGIES[@]}"; do
        for PLACE in "${PLACEMENTS[@]}"; do
            for config in "${HYBRID_CONFIGS[@]}"; do
                IFS=' ' read -r N_PROCESSOR OMP_NUM_THREADS <<< "$config"
                run_dir="$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}_place${PLACE}"
                    if [ ! -d "$run_dir" ]; then
                        echo "Missing: hybrid_island pop $POP_SIZE top $TOPOLOGY threads $OMP_NUM_THREADS cpus $N_PROCESSOR place $PLACE"
                    else
                        err_file="$run_dir/err"
                        if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                            echo "Error: hybrid_island pop $POP_SIZE top $TOPOLOGY threads $OMP_NUM_THREADS cpus $N_PROCESSOR place $PLACE"
                        fi
                    fi
            done
        done
    done
done

echo "Checking hybrid_master_slave:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for PLACE in "${PLACEMENTS[@]}"; do
        for config in "${HYBRID_CONFIGS[@]}"; do
            IFS=' ' read -r N_PROCESSOR OMP_NUM_THREADS <<< "$config"
            run_dir="$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_place${PLACE}"
                if [ ! -d "$run_dir" ]; then
                    echo "Missing: hybrid_master_slave pop $POP_SIZE threads $OMP_NUM_THREADS cpus $N_PROCESSOR place $PLACE"
                else
                    err_file="$run_dir/err"
                    if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                        echo "Error: hybrid_master_slave pop $POP_SIZE threads $OMP_NUM_THREADS cpus $N_PROCESSOR place $PLACE"
                    fi
                fi
        done
    done
done

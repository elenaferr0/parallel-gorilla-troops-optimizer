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

OMP_NUM_THREADS_COUNT=(8 16)

# mpi_island, hybrid_island:
N_PROCESSORS_I=(1 2 4 8 16 32 64)

# mpi_master_slave, hybrid_master_slave:
N_PROCESSORS_MS=(2 4 8 16 32 64 128)

# Hybrid configurations: pairs of (MPI ranks, OMP threads)
HYBRID_CONFIGS=("2 16" "4 8" "8 4" "16 2")

echo "Checking serial:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    run_dir="$PROJ_ROOT/serial/output/run_pop${POP_SIZE}"
        if [ ! -d "$run_dir" ]; then
            echo "Missing: serial pop $POP_SIZE"
        else
            err_file="$run_dir/err"
            if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                echo "Error: serial pop $POP_SIZE"
            fi
        fi
done

echo "Checking mpi_island:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for TOPOLOGY in "${TOPOLOGIES[@]}"; do
        for N_PROCESSOR in "${N_PROCESSORS_I[@]}"; do
            run_dir="$PROJ_ROOT/parallel/mpi_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_top${TOPOLOGY}"
                if [ ! -d "$run_dir" ]; then
                    echo "Missing: mpi_island pop $POP_SIZE top $TOPOLOGY cpus $N_PROCESSOR"
                else
                    err_file="$run_dir/err"
                    if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                        echo "Error: mpi_island pop $POP_SIZE top $TOPOLOGY cpus $N_PROCESSOR"
                    fi
                fi
        done
    done
done

echo "Checking mpi_master_slave:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for N_PROCESSOR in "${N_PROCESSORS_MS[@]}"; do
        run_dir="$PROJ_ROOT/parallel/mpi_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}"
            if [ ! -d "$run_dir" ]; then
                echo "Missing: mpi_master_slave pop $POP_SIZE cpus $N_PROCESSOR"
            else
                err_file="$run_dir/err"
                if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                    echo "Error: mpi_master_slave pop $POP_SIZE cpus $N_PROCESSOR"
                fi
            fi
    done
done

echo "Checking hybrid_island:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for TOPOLOGY in "${TOPOLOGIES[@]}"; do
        for config in "${HYBRID_CONFIGS[@]}"; do
            IFS=' ' read -r N_PROCESSOR OMP_NUM_THREADS <<< "$config"
            run_dir="$PROJ_ROOT/parallel/hybrid_island/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}_top${TOPOLOGY}"
                if [ ! -d "$run_dir" ]; then
                    echo "Missing: hybrid_island pop $POP_SIZE top $TOPOLOGY threads $OMP_NUM_THREADS cpus $N_PROCESSOR"
                else
                    err_file="$run_dir/err"
                    if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                        echo "Error: hybrid_island pop $POP_SIZE top $TOPOLOGY threads $OMP_NUM_THREADS cpus $N_PROCESSOR"
                    fi
                fi
        done
    done
done

echo "Checking hybrid_master_slave:"
for POP_SIZE in "${POP_SIZES[@]}"; do
    for config in "${HYBRID_CONFIGS[@]}"; do
        IFS=' ' read -r N_PROCESSOR OMP_NUM_THREADS <<< "$config"
        run_dir="$PROJ_ROOT/parallel/hybrid_master_slave/output/run_pop${POP_SIZE}_cpus${N_PROCESSOR}_threads${OMP_NUM_THREADS}"
            if [ ! -d "$run_dir" ]; then
                echo "Missing: hybrid_master_slave pop $POP_SIZE threads $OMP_NUM_THREADS cpus $N_PROCESSOR"
            else
                err_file="$run_dir/err"
                if [ -f "$err_file" ] && [ -s "$err_file" ]; then
                    echo "Error: hybrid_master_slave pop $POP_SIZE threads $OMP_NUM_THREADS cpus $N_PROCESSOR"
                fi
            fi
    done
done

#include "utils/timer.h"
#include <time.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <errno.h>
#include <mpi.h>

static struct timespec start_time;
static int started = 0; // single-threaded per-process
static FILE *log_fp = NULL;
static char output_dir_store[4096] = {0};

static int mpi_rank = -1;
static int mpi_rank_known = 0;

static void ensure_mpi_rank(void) {
    if (mpi_rank_known) return;
    mpi_rank_known = 1;
    int initialized = 0;
    if (MPI_Initialized(&initialized) == MPI_SUCCESS && initialized) {
        MPI_Comm_rank(MPI_COMM_WORLD, &mpi_rank);
    } else {
        mpi_rank = -1;
    }
}

static void ensure_log_file_open(void) {
    if (log_fp) return;
    if (output_dir_store[0] == '\0') {
        log_fp = NULL;
        return;
    }
    const char *outdir = output_dir_store;
    if (mkdir(outdir, 0755) != 0) {
        if (errno != EEXIST) {
            log_fp = NULL;
            return;
        }
    }
    char path[4096];
    size_t n;
    if (mpi_rank >= 0) {
        n = snprintf(path, sizeof(path), "%s/stages_timing_rank_%d.log", outdir, mpi_rank);
    } else {
        n = snprintf(path, sizeof(path), "%s/stages_timing_rank_unknown.log", outdir);
    }
    if (n >= sizeof(path)) {
        log_fp = NULL;
        return;
    }

    log_fp = fopen(path, "a");
    if (!log_fp) log_fp = NULL;
}

void timer_start(const char *output_dir) {
    if (!started) {
        started = 1;
        if (output_dir && output_dir[0] != '\0') {
            strncpy(output_dir_store, output_dir, sizeof(output_dir_store) - 1);
            output_dir_store[sizeof(output_dir_store) - 1] = '\0';
        }
        ensure_mpi_rank();
        clock_gettime(CLOCK_MONOTONIC, &start_time);
        ensure_log_file_open();
        if (log_fp) {
            if (mpi_rank >= 0)
                fprintf(log_fp, "[rank %d] [tick] timer started\n", mpi_rank);
            else
                fprintf(log_fp, "[rank ?] [tick] timer started\n");
            fflush(log_fp);
        }
    }
}

void log_stage_time(const char *label) {
    if (label == NULL) {
        return;
    }
    if (!started) {
        timer_start(NULL);
    }
    ensure_mpi_rank();
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    double seconds = (double) (now.tv_sec - start_time.tv_sec) + (double) (now.tv_nsec - start_time.tv_nsec) / 1e9;
    ensure_log_file_open();
    if (log_fp) {
        if (mpi_rank >= 0)
            fprintf(log_fp, "[rank %d] [tick] %s: %.6f s\n", mpi_rank, label, seconds);
        else
            fprintf(log_fp, "[rank ?] [tick] %s: %.6f s\n", label, seconds);
        fflush(log_fp);
    } else {
        if (mpi_rank >= 0)
            fprintf(stderr, "[rank %d] [tick] %s: %.6f s\n", mpi_rank, label, seconds);
        else
            fprintf(stderr, "[rank ?] [tick] %s: %.6f s\n", label, seconds);
    }
}

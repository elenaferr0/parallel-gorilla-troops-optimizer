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

/* track current open path so we can reopen if rank/path changes */
static char current_log_path[4096] = {0};

static void ensure_mpi_rank(void) {
    if (mpi_rank_known) return;
    mpi_rank_known = 1;
    /* assume MPI is initialized and rank is available */
    MPI_Comm_rank(MPI_COMM_WORLD, &mpi_rank);
}

static void ensure_log_file_open(void) {
    /* no output dir configured -> no file */
    if (output_dir_store[0] == '\0') {
        /* close any previously opened file */
        if (log_fp) {
            fclose(log_fp);
            log_fp = NULL;
            current_log_path[0] = '\0';
        }
        return;
    }

    const char *outdir = output_dir_store;
    if (mkdir(outdir, 0755) != 0) {
        if (errno != EEXIST) {
            /* can't ensure dir -> close any open file and give up */
            if (log_fp) {
                fclose(log_fp);
                log_fp = NULL;
                current_log_path[0] = '\0';
            }
            return;
        }
    }

    char desired_path[4096];
    /* always write per-rank file (assume rank available) */
    size_t n = snprintf(desired_path, sizeof(desired_path), "%s/timing.rank_%d.log", outdir, mpi_rank);
    if (n >= sizeof(desired_path)) return;

    /* if already open and path matches, keep it */
    if (log_fp && current_log_path[0] != '\0' && strcmp(current_log_path, desired_path) == 0) {
        return;
    }

    /* if already open but path differs, close it first */
    if (log_fp) {
        fclose(log_fp);
        log_fp = NULL;
        current_log_path[0] = '\0';
    }

    log_fp = fopen(desired_path, "w");
    if (!log_fp) {
        /* leave current_log_path empty on failure */
        current_log_path[0] = '\0';
        return;
    }
    /* store the path of the opened file */
    strncpy(current_log_path, desired_path, sizeof(current_log_path) - 1);
    current_log_path[sizeof(current_log_path) - 1] = '\0';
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
            fprintf(log_fp, "[rank %d] [tick] timer started\n", mpi_rank);
            fflush(log_fp);
        }
    }
}

void tick(const char *label) {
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
        fprintf(log_fp, "[rank %d] [tick] %s: %.6f s\n", mpi_rank, label, seconds);
        fflush(log_fp);
    } else {
        fprintf(stderr, "[rank %d] [tick] %s: %.6f s\n", mpi_rank, label, seconds);
    }
}

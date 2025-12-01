#include "utils/timer.h"
#include <time.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <errno.h>

static struct timespec start_time;
static int started = 0; // single-threaded: no atomic required
static FILE *log_fp = NULL;
static char output_dir_store[4096] = {0};

static void ensure_log_file_open(void) {
    if (log_fp) return;
    if (output_dir_store[0] == '\0') {
        log_fp = NULL; // fallback to stderr
        return;
    }
    const char *outdir = output_dir_store;
    // Try to create the output directory (ignore errors if it already exists)
    if (mkdir(outdir, 0755) != 0) {
        if (errno != EEXIST) {
            // Could not create directory; fall back to stderr
            log_fp = NULL;
            return;
        }
    }
    // Build filepath
    char path[4096];
    size_t n = snprintf(path, sizeof(path), "%s/timing.log", outdir);
    if (n >= sizeof(path)) {
        // path too long; fallback
        log_fp = NULL;
        return;
    }
    log_fp = fopen(path, "a");
    if (!log_fp) {
        // fallback to stderr
        log_fp = NULL;
    }
}

void timer_start(const char *output_dir) {
    if (!started) {
        started = 1;
        if (output_dir && output_dir[0] != '\0') {
            strncpy(output_dir_store, output_dir, sizeof(output_dir_store) - 1);
            output_dir_store[sizeof(output_dir_store) - 1] = '\0';
        }
        clock_gettime(CLOCK_MONOTONIC, &start_time);
        ensure_log_file_open();
        if (log_fp) {
            fprintf(log_fp, "[tick] timer started\n");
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
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    double seconds = (double) (now.tv_sec - start_time.tv_sec) + (double) (now.tv_nsec - start_time.tv_nsec) / 1e9;
    ensure_log_file_open();
    if (log_fp) {
        fprintf(log_fp, "[tick] %s: %.6f s\n", label, seconds);
        fflush(log_fp);
    } else {
        fprintf(stderr, "[tick] %s: %.6f s\n", label, seconds);
    }
}

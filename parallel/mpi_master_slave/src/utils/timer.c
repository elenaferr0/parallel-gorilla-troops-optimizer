#include "utils/timer.h"
#include <time.h>
#include <stdio.h>

static struct timespec start_time;
static int started = 0; // single-threaded per-process

void timer_start(void) {
    if (!started) {
        started = 1;
        clock_gettime(CLOCK_MONOTONIC, &start_time);
    }
}

void tick(const char *label) {
    if (!started) {
        timer_start();
    }
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    double seconds = (now.tv_sec - start_time.tv_sec) + (now.tv_nsec - start_time.tv_nsec) / 1e9;
    if (label) {
        fprintf(stderr, "[tick] %s: %.6f s\n", label, seconds);
    } else {
        fprintf(stderr, "[tick] %.6f s\n", seconds);
    }
}

#ifndef MPI_MASTER_SLAVE_UTILS_TIMER_H
#define MPI_MASTER_SLAVE_UTILS_TIMER_H

// Start the reference timer and set where tick logs will be written (output_dir can be NULL to use stderr).
void timer_start(const char *output_dir);

// Log elapsed time since timer_start (or program start if timer_start wasn't called).
// If label is non-NULL it will be printed with the elapsed time.
void log_stage_time(const char *label);

#endif // MPI_MASTER_SLAVE_UTILS_TIMER_H
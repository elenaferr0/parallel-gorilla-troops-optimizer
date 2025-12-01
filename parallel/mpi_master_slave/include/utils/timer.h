#ifndef MPI_MASTER_SLAVE_UTILS_TIMER_H
#define MPI_MASTER_SLAVE_UTILS_TIMER_H

// Start the reference timer. If not called explicitly, tick() will initialize on first use.
void timer_start(void);

// Log elapsed time since timer_start (or program start if timer_start wasn't called).
// If label is non-NULL it will be printed with the elapsed time.
void tick(const char *label);

#endif // MPI_MASTER_SLAVE_UTILS_TIMER_H


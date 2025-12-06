#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <string.h>

#include "gto/gorilla_troops_optimizer.h"
#include "utils/timer.h"

int main(int argc, char **argv) {
    // Seed the random number generator
    srand((unsigned int) time(NULL));

    double exec_timings[3];

    // Optional output directory: argv[7] or env OUTPUT_DIR or default ./output
    const char *output_dir = NULL;
    if (argc >= 8 && argv[7] != NULL && argv[7][0] != '\0') {
        output_dir = argv[7];
    } else {
        const char *env_out = getenv("OUTPUT_DIR");
        if (env_out != NULL && env_out[0] != '\0') output_dir = env_out;
        else output_dir = "./output";
    }

    // Start the global timer for log_stage_time() calls with the resolved output_dir
    timer_start(output_dir);

    exec_timings[0] = get_elapsed_time();

    // No defaults here; main requires all args (dataset_path pop_size max_iter lower_bound upper_bound variables_no)
    if (argc < 7) {
        fprintf(stderr, "Usage: %s dataset_path pop_size max_iter lower_bound upper_bound variables_no [output_dir]\n",
                argv[0]);
        return 1;
    }

    const char *dataset_path = argv[1];
    if (dataset_path == NULL || dataset_path[0] == '\0') {
        fprintf(stderr, "Error: dataset_path is empty\n");
        return 1;
    }

    // Parse required positional args
    char *endptr = NULL;
    const long pop_size_l = strtol(argv[2], &endptr, 10);
    if (endptr == argv[2] || pop_size_l <= 0) {
        fprintf(stderr, "Error: invalid pop_size '%s'\n", argv[2]);
        return 1;
    }
    const int pop_size = (int) pop_size_l;

    endptr = NULL;
    const long max_iter_l = strtol(argv[3], &endptr, 10);
    if (endptr == argv[3] || max_iter_l <= 0) {
        fprintf(stderr, "Error: invalid max_iter '%s'\n", argv[3]);
        return 1;
    }
    const int max_iter = (int) max_iter_l;

    endptr = NULL;
    double lower_bound = strtod(argv[4], &endptr);
    if (endptr == argv[4]) {
        fprintf(stderr, "Error: invalid lower_bound '%s'\n", argv[4]);
        return 1;
    }

    endptr = NULL;
    double upper_bound = strtod(argv[5], &endptr);
    if (endptr == argv[5]) {
        fprintf(stderr, "Error: invalid upper_bound '%s'\n", argv[5]);
        return 1;
    }

    endptr = NULL;
    const long variables_no_l = strtol(argv[6], &endptr, 10);
    if (endptr == argv[6] || variables_no_l <= 0) {
        fprintf(stderr, "Error: invalid variables_no '%s'\n", argv[6]);
        return 1;
    }
    const int variables_no = (int) variables_no_l;

    if (lower_bound >= upper_bound) {
        fprintf(stderr, "Warning: lower_bound >= upper_bound (%f >= %f). Swapping values.\n", lower_bound, upper_bound);
        const double t = lower_bound;
        lower_bound = upper_bound;
        upper_bound = t;
    }

    // Results allocation
    double silverback_score;
    double *silverback = malloc(variables_no * sizeof(double));
    if (!silverback) {
        fprintf(stderr, "Allocation failed\n");
        return 1;
    }
    int conv_size = (max_iter + 99) / 100;
    int *convergence_iterations = malloc(conv_size * sizeof(int));
    double *convergence_values = malloc(conv_size * sizeof(double));
    if (!convergence_iterations || !convergence_values) {
        free(silverback);
        fprintf(stderr, "Allocation failed\n");
        return 1;
    }

    printf("Running serial GTO: dataset=%s pop_size=%d, max_iter=%d, bounds=[%f,%f], variables=%d output_dir=%s\n",
           dataset_path, pop_size, max_iter, lower_bound, upper_bound, variables_no, output_dir);

    // Call the GTO function and time the whole run
    int num_stored;
    GTO(pop_size, max_iter, lower_bound, upper_bound, variables_no,
        &silverback_score, silverback, convergence_iterations, convergence_values, &num_stored, dataset_path, exec_timings);

    exec_timings[2] = get_elapsed_time();

    // Log total elapsed
    log_stage_time("total runtime");

    // write_convergence_csv(convergence_iterations, convergence_values, num_stored, output_dir);

    // Write exec_timings to a log file
    {
        char filename[1024];
        snprintf(filename, sizeof(filename), "%s/exec_timings.log", output_dir);
        FILE *fp = fopen(filename, "w");
        if (fp) {
            fprintf(fp, "Start time: %.6f\n", exec_timings[0]);
            fprintf(fp, "Time after dataset loaded: %.6f\n", exec_timings[1]);
            fprintf(fp, "Final time: %.6f\n", exec_timings[2]);
            fclose(fp);
        } else {
            fprintf(stderr, "Failed to open %s for writing\n", filename);
        }
    }

    log_stage_time("wrote convergence curve");

    printf("Final Silverback Score: %lf\n", silverback_score);
    printf("\n");

    // Cleanup
    free(silverback);
    free(convergence_iterations);
    free(convergence_values);

    return 0;
}
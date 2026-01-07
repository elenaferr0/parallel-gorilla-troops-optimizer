#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#show: init-glossary.with(defs)

= Implementation <sec:implementation>
This section describes implementation details of the parallel @gto algorithm, starting from the data sources and objective function used for testing, and then discussing the specifics of each developed implementation.

The described parallelization strategies have been implemented in the C programming language @GTOParallelCode.

== Datasets <sec:datasets>
To evaluate the performance and scalability of the parallel @gto implementations, three synthetic random datasets have been generated. Each consists of a set of uniformly-distributed points in an 100-dimensional search space, with population sizes of 256, 512 and 1024 individuals, respectively. In other words, the optimization problems solved by @gto operate on 100 variables and involve evaluating 256, 512 and 1024 candidate solutions per iteration.

== Objective function
The CEC2017 benchmark suite is a collection of test functions frequently used in optimization literature to evaluate the performance of algorithms @CEC2017. Among these, the Rosenbrock function has been selected as the objective function for testing the parallel @gto implementation; this function features a narrow, curved valley that contains the global minimum. The choice of this function is motivated by the fact that finding the valley is trivial, but converging to the global minimum is difficult due to the its shape. It is defined as follows for a N-dimensional input vector:
$
  f(x) = sum_(i = 1)^(N-1) [100 * (x_(i+1) - x_i^2)^2 + (1 - x_i)^2]
$

@fig:rosenbrock-func illustrates the Rosenbrock function in a 3-dimensional space, where the global minimum is located at the point (1, 1, 1) with a function value of 0.

#figure(
  image("../imgs/rosenbrock_function.png", width: 40%),
  caption: [Rosenbrock function in 3D],
) <fig:rosenbrock-func>

== MPI @im implementation <sec:implementation-im>
The main steps of the @mpi @im implementation of the @gto algorithm can be described as follows:
+ Process 0 broadcasts the command line arguments to all ranks using a custom @mpi data type. This data type encapsulates the configuration parameters needed by the algorithm, such as population size or number of variables;
+ Each rank reads its own portion of the dataset from file;
+ Each rank computes the initial fitness values for its own population and identifies its local silverback;
+ The exploration and exploitation phases are executed independently on each rank's population, following the same logic as the sequential version;
+ Every 100 iterations, ranks exchange individuals according to the selected topology:
  + Each rank sends its silverback to its neighboring ranks and receives their silverbacks. Communication is performed using @mpi's `Sendrecv` function to avoid deadlocks, according to the pre-defined topology;
  + Each rank receives one or more individuals from other ranks and replaces its worst individuals with the received ones;
+ At the end of the optimization process, each rank builds a struct containing its rank and its best individual's fitness. An `Allreduce` operation with the `MINLOC` operator is used to determine which rank has the overall best individual. Such rank will then send its best individual's variables to rank 0 using a simple `Send` operation with a floating point array representing the individual's variables as payload. This approach avoids all ranks sending their best individuals to rank 0, which would create unnecessary communication overhead.


== MPI @ms implementation <sec:implementation-ms>

#let part(col) = box(height: 10pt, width: 100%, fill: col)

#let row(children: array, align: none, col-gutter: 0pt, row-gutter: 0pt) = grid(
  columns: children.len(),
  column-gutter: col-gutter,
  row-gutter: row-gutter,
  ..children,
)

#let col(children: array, align: none, row-gutter: 0pt) = grid(
  rows: children.len(),
  align: if align != none { align } else { center },
  column-gutter: 0pt,
  row-gutter: row-gutter,
  ..children,
)

#let mpi-master-slave-buffer-send = {
  let gorilla_perc = 70%
  let fitness_perc = 20%
  let silverback_pos_perc = 8%
  let silverback_perc = 2%
  set text(size: 9pt)

  [
    #figure(
      [
        #grid(
          inset: 0pt,
          column-gutter: 0pt,
          row-gutter: 0pt,
          columns: (gorilla_perc, fitness_perc, silverback_pos_perc, silverback_perc),
          part(blue), part(green), part(red), part(yellow),
        )
        #col(
          align: start,
          row-gutter: 5pt,
          children: (
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: blue),
                [
                  Gorilla positions:
                  $"SubpopSize" * "VarNo"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: green),
                [
                  Gorilla fitnesses:
                  $"SubpopSize"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: red),
                [
                  Global silverback position:
                  $"VarNo"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: yellow),
                [
                  Global silverback fitness:
                  1
                ],
              ),
            ),
          ),
        )
      ],
      caption: [Data layout of the buffer used to send subpopulations from the master to the slave processes in the @ms implementation. $"SubpopSize"$ is the size of the subpopulation assigned to each slave process, while $"VarNo"$ is the number of variables for each individual. Numbers represent the count of floating point values for each section of the buffer.],
    ) <fig:mpi-master-slave-buffer-send>
  ]
}

#let mpi-master-slave-buffer-recv = {
  let gorilla_perc = 70%
  let fitness_perc = 20%
  let silverback_idx_perc = 2%
  let silverback_perc = 2%
  set text(size: 9pt)

  [
    #figure(
      [
        #grid(
          inset: 0pt,
          column-gutter: 0pt,
          row-gutter: 0pt,
          columns: (gorilla_perc, fitness_perc, silverback_idx_perc, silverback_perc),
          part(blue), part(green), part(red), part(yellow),
        )
        #col(
          align: start,
          row-gutter: 5pt,
          children: (
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: blue),
                [
                  Gorilla positions:
                  $"SubpopSize" * "VarNo"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: green),
                [
                  Gorilla fitnesses:
                  $"SubpopSize"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: red),
                [
                  Global silverback index:
                  1
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: yellow),
                [
                  Global silverback fitness:
                  1
                ],
              ),
            ),
          ),
        )
      ],
      caption: [Data layout of the buffer used to send subpopulations from the slave processes to the master in the @ms implementation. 
      $"SubpopSize"$ is the size of the subpopulation assigned to each slave process, while $"VarNo"$ is the number of variables for each individual. Numbers represent the count of floating point values for each section of the buffer.],
    ) <fig:mpi-master-slave-buffer-recv>
  ]
}

The functioning of the @mpi @ms implementation of the @gto algorithm can be summarized as follows:
+ The master process (rank 0) broadcasts command line arguments to all ranks using a custom @mpi data type. This data type encapsulates the configuration parameters needed by the algorithm, such as population size or number of variables;
+ The master process reads the entire dataset from file;
+ The master process splits the population into subpopulations and scatters them to all ranks using the `Scatterv` function. The reason behind using `Scatterv` instead of `Scatter` is that the population size may not be evenly divisible by the number of ranks; thus, `Scatterv` allows for distributing different counts of individuals to each rank. Furthermore, the master process does not receive any individuals;
+ Each slave process receives its chunk of individuals, their fitness values, the global silverback and its fitness value. All these variables are floating point numbers and are packed into a single buffer. Note that the master must send the global silverback's position and fitness to all slaves, given that the silverback could be located in any subpopulation and thus not available to a specific slave process.
  @fig:mpi-master-slave-buffer-send illustrates the data layout of the buffer used for this communication.
   #mpi-master-slave-buffer-send
+ Each slave process performs exploration and exploitation phases on its chunk of individuals;
+ Each slave process sends back its gorilla positions and fitness values to the master process, along with the global index and fitness of its local silverback. The master process gathers all subpopulations from the slave processes using `Gatherv`. @fig:mpi-master-slave-buffer-recv illustrates the data layout of the buffer used for this communication. To reduce communication overhead, slaves only send back the global index of their silverback instead of the entire vector representing its position, since that would involve duplicating all variables for that individual.#footnote[Each slave can compute an index corresponding to the starting index of its subpopulation with respect to the global population. By adding its local index of the silverback to this starting index, it can determine the global index of its silverback.] By using this index, the master can easily retrieve the silverback's position from the received subpopulation data.
  #mpi-master-slave-buffer-recv
+ The master process updates the global population with the received subpopulations and computes the new silverback by comparing the silverbacks received from the slave processes;
+ At the end of the optimization, the master process has the overall best individual.

== Hybrid MPI and OpenMP @im
Several opportunities for multi-threading within each @mpi process have been identified; in order to assess which sections of the code would benefit most from this parallelization, @omp directives have been incrementally added to different parts of the code, and the resulting performance improvements have been measured.
The final implementation includes @omp parallelization in the following sections of the algorithm:
+ The update of silverback variables when a better individual is found during the initial fitness evaluation loop. Note that exclusively the internal loop updating the silverback's variables has been parallelized with @omp, while the outer loop over the population remains sequential. This choice resulted in a more significant performance improvement compared to parallelizing the whole evaluation loop, likely due to not needing a critical section when updating the silverback's position and fitness value;
+ Copying the initial $X$ variables to the corresponding $G X$ variables;
+ The exploitation phase's main loop, where each gorilla updates its position based on the silverback's position @eq:explt-follow-silverback and applies the competition for adult females operator @eq:explt-competition-females.

None of these three sections present data dependencies that would prevent their parallelization with @omp. 

It is also worth mentioning that attempts to parallelize other sections of the code have been made, such as the objective function's computation or the group formation operation. However, these efforts did not yield significant performance improvements, but rather negatively impacted the overall execution time, possibly due to the overhead introduced by thread management and synchronization outweighing the benefits of parallel execution in those specific sections.

Finally, the exploration phase loop has not been parallelized with @omp because of the data dependency issue detailed in @sec:explr-loop-data-deps; to avoid modifying the algorithm's behavior, this section has been purposefully left as a sequential region.

=== Random number generation
The standard `rand()` function available in the C programming language is not thread-safe as it relies on a hidden, shared global state; for this reason, the @omp `threadprivate` directive has been utilized to keep a local instance of the random number generator state for each thread, allowing them to generate random numbers independently without interfering with each other.

== Hybrid MPI and OpenMP @ms
Analogously to the hybrid @mpi and @omp implementation of the @gto @im, multi-threading opportunities within each @mpi process have been explored for the @ms version as well. The final implementation includes @omp parallelization in the following sections of the master process' code:
+ Splitting of the entire population into the different @subpop:pl for each slave process and computing the corresponding displacements, as previously described in @sec:ms-model-data-deps. This section has been parallelized with @omp after applying loop fissioning to eliminate data dependencies;
+ Computing the total size of all @subpop:pl to be gathered from all slave processes. This calculation is done through a parallel reduction operation;
+ Unpacking of the @subpop:pl received from all the slave processes and the updating of the global population accordingly. This operation has also been parallelized with @omp after applying loop fissioning to eliminate data dependencies.

For what concerns the slave processes instead, the exploitation phase's main loop has been parallelized with @omp, similarly to the previously described hybrid @im version.

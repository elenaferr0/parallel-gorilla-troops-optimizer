#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#show: init-glossary.with(defs)

= Implementation <sec:implementation>
// - A link to the repo must be provided too
This section describes implementation details of the parallel @gto algorithm, starting from the data sources and objective function used for testing, and then discussing the specifics of each parallel implementation developed: the @mpi @im, the @mpi @ms, and the respective hybrid @mpi and @omp versions.

== Datasets <sec:datasets>
To evaluate the performance and scalability of the parallel @gto implementations, three synthetic random datasets have been generated. Each consists of a set of uniformly-distributed points in an 100-dimensional search space, with population sizes of 512, 1024, and 2048 individuals, respectively. In other words, in this work the optimization problems solved by @gto operate on 100 variables and involve evaluating 512, 1024, or 2048 candidate solutions per iteration.

== Objective function
The CEC2017 benchmark suite is a collection of test functions frequently used in optimization literature to evaluate the performance of algorithms @CEC2017. Among these, the Rosenbrock function has been selected as the objective function for testing the parallel @gto implementations in this work; this function features a narrow, curved valley that contains the global minimum. While converging to the valley is relatively trivial, reaching the global minimum is challenging due to the function's shape. It is defined as follows for a N-dimensional input vector:
$
  f(x) = sum_(i = 1)^(N-1) [100 * (x_(i+1) - x_i^2)^2 + (1 - x_i)^2]
$

@fig:rosenbrock-func illustrates the Rosenbrock function in a 3-dimensional space, where the global minimum is located at the point (1, 1, 1) with a function value of 0.

#figure(
  image("../imgs/rosenbrock_function.png", width: 60%),
  caption: [Rosenbrock function in 3D],
) <fig:rosenbrock-func>

== MPI @im implementation <sec:implementation-im>
The functioning of the @mpi @im implementation of the @gto algorithm can be summarized as follows:
+ Process 0 broadcasts the command line arguments to all ranks using a custom @mpi data type to encapsulate the configuration parameters;
+ Each rank reads its own portion of the dataset from file;
+ Each rank computes the initial fitness values for its own population and identifies its local silverback;
+ The exploration and exploitation phases are executed independently on each rank's population, following the same logic as the sequential version;
+ Every 100 iterations, ranks exchange individuals according to the selected topology:
  + Each rank selects its best individuals to send to the next rank;
  + Communication is performed using @mpi's `Sendrecv` function to avoid deadlocks, following the defined topology;
  + Each rank receives individuals from other ranks and replaces its worst individuals with the received ones;
+ At the end of the optimization process, each rank builds a struct containing its best individual's fitness and its rank. An `Allreduce` operation with the `Minloc` operator is used to determine which rank has the overall best individual. The rank with the best individual then sends it to rank 0 (unless it is rank 0 itself) to minimize communication bandwidth, using simple `Send` and `Recv` operations with a double array representing the individual's variables.


== MPI @ms implementation <sec:implementation-ms>

#let part(col) = box(height: 20pt, width: 100%, fill: col)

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

  [
    #figure(
      [
        #grid(
          inset: 0pt,
          column-gutter: 0pt,
          row-gutter: 0pt,
          columns: (gorilla_perc, fitness_perc, silverback_pos_perc, silverback_perc),
          stroke: 0.5pt + black,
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
                  $"SubPopSize" * "VarNo"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: green),
                [
                  Gorilla fitnesses:
                  $"SubPopSize"$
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
      caption: [Data layout of the buffer used to send subpopulations from the master to the slave processes in the @ms implementation.],
    ) <fig:mpi-master-slave-buffer-send>
  ]
}

#let mpi-master-slave-buffer-recv = {
  let gorilla_perc = 70%
  let fitness_perc = 20%
  let silverback_idx_perc = 2%
  let silverback_perc = 2%

  [
    #figure(
      [
        #grid(
          inset: 0pt,
          column-gutter: 0pt,
          row-gutter: 0pt,
          columns: (gorilla_perc, fitness_perc, silverback_idx_perc, silverback_perc),
          stroke: 0.5pt + black,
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
                  $"SubPopSize" * "VarNo"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: green),
                [
                  Gorilla fitnesses:
                  $"SubPopSize"$
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: red),
                [
                  Local silverback index:
                  1
                ],
              ),
            ),
            row(
              col-gutter: 5pt,
              children: (
                square(width: 8pt, fill: yellow),
                [
                  Local silverback fitness:
                  1
                ],
              ),
            ),
          ),
        )
      ],
      caption: [Data layout of the buffer used to send subpopulations from the slave processes to the master in the @ms implementation.],
    ) <fig:mpi-master-slave-buffer-recv>
  ]
}

The functioning of the @mpi @ms implementation of the @gto algorithm can be summarized as follows:
+ The master process (rank 0) broadcasts the command line arguments to all ranks using a custom @mpi data type to encapsulate the configuration parameters;
+ The master process reads the entire dataset from file;
+ The master process splits the population into subpopulations and scatters them to all ranks using `Scatterv`; this function allows for uneven distribution of individuals among ranks, as the population size may not be divisible by the number of ranks. Furthermore, the master process does not receive any individuals;
+ Each slave process receives its chunk of individuals, their fitness values, the global silverback and its fitness value. All these variables are floating point numbers and are packed into a single double array buffer. Note that in this case the master slave must send the global silverback's position and fitness to all slaves, given that the silverback could be located in any subpopulation and thus not available to a specific slave process.
  @fig:mpi-master-slave-buffer-send illustrates the data layout of the buffer used for this communication.
   #mpi-master-slave-buffer-send
+ Each slave process performs exploration, and exploitation phases on its chunk of individuals;
+ Each slave process sends back its gorilla positions and fitness values to the master process, along with the index and fitness of its local silverback.  The master process gathers all subpopulations from the slave processes using `Gatherv`. @fig:mpi-master-slave-buffer-recv illustrates the data layout of the buffer used for this communication. To reduce communication overhead, slaves only send back the global index of their silverback instead of its full position, that would involve duplicating all variables for that individual. Given that a each slave knows the starting index of its subpopulation within the global population, it can compute the global index of its silverback by adding its local index to this starting index. The master process can then retrieve each slave's local silverback position from the received subpopulations.
  #mpi-master-slave-buffer-recv
+ The master process updates the global population with the received subpopulations and computes the new silverback by only considering the silverbacks received from the slave processes;
+ At the end of the optimization process, the master process has the overall best individual.

/*
- cmd line args are broadcasted to all ranks (configuration)
- rank 0 reads the entire dataset from file
- rank 0 splits the population into subpopulations and scatters them to all ranks. Scatterv is used since the population size may not be divisible by the number of ranks and also because master does not receive individuals
- slave receives its chunk of individuals
- compute fitness, exploration and exploitation on that chunk
- send back individual positions and fitnesses to master + global idx silverback (explain how computed)+ fitness silverback
[positions: subpop_size * variables_no] + [fitness: subpop_size] + [silverback idx: 1] + [silverback fit: 1]
- master gathers all subpopulations from slaves (Gatherv)
- master updates the global population with the received subpopulations and computes the new silverback (only looks through the received silverbacks from slaves)
- in the end master will have the best individual overall

*/


== Hybrid MPI and OpenMP @im
The hybrid @mpi and @omp implementation of the @gto algorithm combines distributed memory parallelism using @mpi with shared memory parallelism using @omp. Several opportunities for multi-threading within each @mpi process have been identified; in order to assess which sections of the code would benefit most from this parallelization, @omp directives have been incrementally added to different parts of the code, and the resulting performance improvements have been measured.
The final implementation includes @omp parallelization in the following sections of the algorithm:
+ Updating the silverback variables when a better individual is found during the initial fitness evaluation loop. Note that exclusively the internal loop updating the silverback's variables has been parallelized with @omp, while the outer loop over the population remains sequential. This choice resulted in a more significant performance improvement compared to parallelizing the whole evaluation loop, likely due to not needing a critical section when updating the silverback's position and fitness value;
+ Copying the initial $X$ variables to the corresponding $G X$ variables;
+ The exploitation phase's main loop, where each gorilla updates its position based on the silverback's position @eq:explt-follow-silverback and applies the competition for adult females operator @eq:explt-competition-females. Note that this loop does not carry any data dependencies, as each gorilla's position update is independent of the others.

It is also worth mentioning that attempts to parallelize other sections of the code have been made, such as the objective function's computation or the group formation operation. However, these efforts did not yield significant performance improvements, possibly due to the overhead introduced by thread management and synchronization outweighing the benefits of parallel execution in those specific sections.

Finally, the exploration phase loop has not been parallelized with @omp because of the data dependency issue detailed in @sec:explr-loop-data-deps; to avoid modifying the algorithm's behavior, this section has been left as a sequential region.

=== Random number generation
#text("TODO: random number generator with static var", red)

== Hybrid MPI and OpenMP @ms
Analogously to the hybrid @mpi and @omp implementation of the @gto @im, the multi-threading opportunities within each @mpi process have been explored for the @ms version as well. The final implementation includes @omp parallelization in the following sections of the master process' code:
+ To compute the total size of all @subpop:pl to be gathered from all the worker processes, through a parallel reduction operation;
+ To split the entire population into the different @subpop:pl for each slave process and compute the corresponding displacements, as previously described in @sec:ms-model-data-deps;
+ To unpack the @subpop:pl received from all the slave processes and update the global population accordingly.

For what concerns the slave processes instead, the exploitation phase's main loop has been parallelized with @omp, similarly to the hybrid @im version described previously.

#text("TODO: discuss modifications", red)

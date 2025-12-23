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

#figure(image("../imgs/rosenbrock_function.png", width: 60%), caption: [Rosenbrock function in 3D]) <fig:rosenbrock-func>

== MPI @im implementation
#lorem(2)
// talk about which MPI functions are used, how data is distributed, how communication is handled, MPI data types...

== MPI @ms implementation
// talk about which MPI functions are used, how data is distributed, how communication is handled, MPI data types...
#lorem(2)

== Hybrid MPI and OpenMP @im
The hybrid @mpi and @omp implementation of the @gto algorithm combines distributed memory parallelism using @mpi with shared memory parallelism using @omp. Several opportunities for multi-threading within each @mpi process have been identified; in order to assess which sections of the code would benefit most from this parallelization, @omp directives have been incrementally added to different parts of the code, and the resulting performance improvements have been measured. 
The final implementation includes @omp parallelization in the following sections of the algorithm:
+ Updating the silverback variables when a better individual is found during the initial fitness evaluation loop. Note that exclusively the internal loop updating the silverback's variables has been parallelized with @omp, while the outer loop over the population remains sequential. This choice resulted in a more significant performance improvement compared to parallelizing the whole evaluation loop, likely due to not needing a critical section when updating the silverback's position and fitness value;
+ Copying the initial $X$ variables to the corresponding $G X$ variables;
+ The exploitation phase's main loop, where each gorilla updates its position based on the silverback's position @eq:explt-follow-silverback and applies the competition for adult females operator @eq:explt-competition-females. Note that this loop does not carry any data dependencies, as each gorilla's position update is independent of the others.

It is also worth mentioning that attempts to parallelize other sections of the code have been made, such as the objective function's computation or the group formation operation. However, these efforts did not yield significant performance improvements, possibly due to the overhead introduced by thread management and synchronization outweighing the benefits of parallel execution in those specific sections.

Finally, the exploration phase loop has not been parallelized with @omp: the _Move to other gorillas operator_ described in @eq:explr-move-to-others introduces a data dependency, as each gorilla's position update relies on the position of another randomly selected one. One option to parallelize this section involves creating a temporary copy of the gorillas' positions before entering the loop, allowing each thread to read from this copy while updating the original positions. While this approach could enable parallelization and improve the overall performance—as confirmed by tests run on this implementation—it would also alter the algorithm's behavior, as all gorillas would base their updates on the previous iteration's position rather than the most recent ones. Even though this modification might not significantly impact the optimization results, it has been decided to maintain the original algorithm's structure to preserve correctness and intended behavior.

#text("TODO: reference to data dep section", red)

=== Random number generation
#text("TODO: random number generator with static var", red)

== Hybrid MPI and OpenMP @ms
Analogously to the hybrid @mpi and @omp implementation of the @gto @im, the multi-threading opportunities within each @mpi process have been explored for the @ms version as well. The final implementation includes @omp parallelization in the following sections of the master process' code:
+ To compute the total size of all @subpop:pl to be gathered from all the worker processes, through a parallel reduction operation;
+ To split the entire population into the different @subpop:pl for each slave process and compute the corresponding displacements;
+ To unpack the @subpop:pl received from all the slave processes and update the global population accordingly.
#text("TODO: reference to data dep section, discuss modifications", red)

For what concerns the slave processes instead, the exploitation phase's main loop has been parallelized with @omp, similarly to the hybrid @im version described previously.
#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#show: init-glossary.with(defs)

= Implementation
// - A link to the repo must be provided too
This section describes implementation details of the parallel @gto algorithm, starting from the data sources and objective function used for testing, and then discussing the specifics of each parallel implementation developed: the @mpi @im, the @mpi @ms, and the respective hybrid @mpi and @omp versions.

== Datasets
// talk about random dataset, which population sizes have been used, how they have been generated
To evaluate the performance and scalability of the parallel @gto implementations, three synthetic random datasets have been generated. Each consists of a set of uniformly-distributed points in an 100-dimensional search space, with population sizes of 512, 1024, and 2048 individuals, respectively. In other words, in this work the optimization problems solved by @gto operate on 100 variables and involve evaluating 512, 1024, or 2048 candidate solutions per iteration.

== Objective function
The CEC2017 benchmark suite is a well-known collection of test functions frequently used in optimization literature to evaluate the performance of algorithms @CEC2017. Among these, the Rosenbrock function has been selected as the objective function for testing the parallel @gto implementations in this work; converging to the valley is relatively trivial, but reaching the global minimum is challenging due to the function's narrow, curved shape. It is defined as follows for a N-dimensional input vector:
$
  f(x) = sum_(i = 1)^(N-1) [100 * (x_(i+1) - x_i^2)^2 + (1 - x_i)^2]
$

@fig:rosenbrock-func illustrates the Rosenbrock function in a 3-dimensional space, where the global minimum is located at the point (1, 1, 1) with a function value of 0.

#figure(image("../imgs/rosenbrock_function.png", width: 80%), caption: [Rosenbrock function in 3D]) <fig:rosenbrock-func>

== MPI @im implementation
#lorem(2)
// talk about which MPI functions are used, how data is distributed, how communication is handled, MPI data types...

=== Data dependencies

== MPI @ms implementation
// talk about which MPI functions are used, how data is distributed, how communication is handled, MPI data types...
#lorem(2)

=== Data dependencies

== Hybrid MPI and OpenMP @im
// talk about how OpenMP is used within each MPI process
#lorem(2)

== Hybrid MPI and OpenMP @ms
// talk about how OpenMP is used within each MPI process
#lorem(2)
#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#show: init-glossary.with(defs)

= Perfomance and scalability analysis
This section presents the experimental setup and the results of the performance and scalability analysis of the parallel @gto implementations described in the previous sections.

 // The student must analyze the performance of the developed implementation in terms of
// execution time, speedup, and efficiency.Both strong scalability and weak scalability should be evaluated where
// possible..

== Experimental setup
// talk about which params (e.g. PBS parameters) have been used for the runs

== Evaluation metrics
// talk about execution time, speedup, efficiency, scalability (strong and weak)

== Results and discussion

=== MPI @im
#let mpi-im-ring-times = (
  "1": ( "512": "-", "1024": "-", "2048": "-" ),
  "2": ( "512": "-", "1024": "-", "2048": "-" ),
  "4": ( "512": "-", "1024": "-", "2048": "-" ),
  "8": ( "512": "-", "1024": "-", "2048": "-" ),
  "16": ( "512": "-", "1024": "-", "2048": "-" ),
  "32": ( "512": "-", "1024": "-", "2048": "-" ),
  "64": ( "512": "-", "1024": "-", "2048": "-" ),
)

#figure(
  table(
    columns: 4,
    [CPUs/Problem Size], [512], [1024], [2048],
    [1], [-], [-], [-],
    [2], [-], [-], [-],
    [4], [-], [-], [-],
    [8], [-], [-], [-],
    [16], [-], [-], [-],
    [32], [-], [-], [-],
    [64], [-], [-], [-]
  ),
  caption: [MPI @im execution times (s) - Ring topology]
) <tbl:mpi-im-ring-times>

#figure(
  table(
    columns: 4,
    [CPUs/Problem Size], [512], [1024], [2048],
    [1], [-], [-], [-],
    [2], [-], [-], [-],
    [4], [-], [-], [-],
    [8], [-], [-], [-],
    [16], [-], [-], [-],
    [32], [-], [-], [-],
    [64], [-], [-], [-]
  ),
  caption: [MPI @im execution times (s) - Hypercube topology]
) <tbl:mpi-im-hypercube-times>

=== MPI @ms
#figure(
  table(
    columns: 4,
    [CPUs/Problem Size], [512], [1024], [2048],
    [1], [-], [-], [-],
    [2], [-], [-], [-],
    [4], [-], [-], [-],
    [8], [-], [-], [-],
    [16], [-], [-], [-],
    [32], [-], [-], [-],
    [64], [-], [-], [-]
  ),
  caption: [MPI @ms execution times (s)]
) <tbl:mpi-ms-times>

=== Hybrid MPI and OpenMP @im
#figure(
  table(
    columns: 4,
    [CPUs/Problem Size], [512], [1024], [2048],
    [1], [-], [-], [-],
    [2], [-], [-], [-],
    [4], [-], [-], [-],
    [8], [-], [-], [-],
    [16], [-], [-], [-],
    [32], [-], [-], [-],
    [64], [-], [-], [-]
  ),
  caption: [Hybrid MPI and OpenMP @im execution times (s) - Ring topology]
) <tbl:hybrid-im-ring-times>

#figure(
  table(
    columns: 4,
    [CPUs/Problem Size], [512], [1024], [2048],
    [1], [-], [-], [-],
    [2], [-], [-], [-],
    [4], [-], [-], [-],
    [8], [-], [-], [-],
    [16], [-], [-], [-],
    [32], [-], [-], [-],
    [64], [-], [-], [-]
  ),
  caption: [Hybrid MPI and OpenMP @im execution times (s) - Hypercube topology]
) <tbl:hybrid-im-hypercube-times>

=== Hybrid MPI and OpenMP @ms

#figure(
  table(
    columns: 4,
    [CPUs/Problem Size], [512], [1024], [2048],
    [1], [-], [-], [-],
    [2], [-], [-], [-],
    [4], [-], [-], [-],
    [8], [-], [-], [-],
    [16], [-], [-], [-],
    [32], [-], [-], [-],
    [64], [-], [-], [-]
  ),
  caption: [Hybrid MPI and OpenMP @ms execution times (s)]
) <tbl:hybrid-ms-times>
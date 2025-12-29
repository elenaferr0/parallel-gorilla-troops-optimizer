#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#import "../utils.typ": format
#show: init-glossary.with(defs)

#let plots-path = "../imgs/plots/"
#let data-path = "../data/"

// Helper to create exec timings tables
#let mpi-exec-timings-table(timings, caption, lbl: none) = [
  #figure(
    table(
      columns: 7,
      table.header(
        [CPUs/Problem Size],
        table.cell([256], colspan: 2),
        table.cell([512], colspan: 2),
        table.cell([1024], colspan: 2),
      ),
      table.header([], [_pack_], [_scatter_], [_pack_], [_scatter_], [_pack_], [_scatter_]),
      ..timings
        .pairs()
        .map(
          ((cpus, runs)) => {
            (
              cpus,
              ..runs
                .pairs()
                .map(
                  ((size, timings)) => {
                    (
                      if "pack" in timings.keys() {
                        format(timings.at("pack"), 2)
                      } else {
                        "-"
                      },
                      if "scatter" in timings.keys() {
                        format(timings.at("scatter"), 2)
                      } else {
                        "-"
                      },
                    )
                  },
                ),
            )
          },
        )
        .flatten(),
    ),
    caption: caption,
  )
  #if lbl != "" {
    label(lbl)
  }
]

#let hybrid-exec-timings-table(timings, caption, lbl: none) = [
  #figure(
    table(
      columns: 7,
      table.header(
        [CPUs/Problem Size],
        table.cell([256], colspan: 2),
        table.cell([512], colspan: 2),
        table.cell([1024], colspan: 2),
      ),
      table.header([], ..range(3).map(it => ([_MPI_], [_Hybrid_])).flatten()),

      ..timings
        .slice(1)
        .flatten()
        .enumerate()
        .map(((i, it)) => if calc.rem(i, 7) == 0 { it } else { format(float(it), 2) }),
    ),
    caption: caption,
  )
  #if lbl != "" {
    label(lbl)
  }
]

#let graph(image_path, caption, lbl: str) = [
  #figure(
    image(image_path, width: 72%),
    caption: caption,
  )
  #label(lbl)
]

= Perfomance and scalability analysis
This section presents the experimental setup and the results of the performance and scalability analysis of the parallel @gto implementations described in the previous paragraphs.

== Experimental setup
In order to evaluate the performance and scalability of the developed parallel @gto implementations, a series of experiments have been conducted on a @hpc cluster. Such experiments have been run using varying numbers of processors (2, 4, 8, 16, 32, and 64) and population sizes (256, 512, and 1024).#footnote[It is worth noting that the MPI Master-Slave implementation requires a minimum of 2 processes to operate correctly, as one process acts as the master while the others function as workers.]

Benchmarks with _pack:excl_ and _scatter:excl_ placing strategies have been run for each @mpi implementation; for what concerns hybrid @mpi and @omp versions instead, only the _pack:excl_ strategy has been employed.
// The _pack:excl_ strategy involves assigning processes to the minimum number of nodes required to accommodate all processes, while _scatter:excl_ ensures each individual chunk is placed on its own separate node. Both grant exclusive access to the allocated nodes.

@tbl:hybrid-configurations lists the combinations of @mpi processes and @omp threads utilized in the hybrid benchmarks.

#{
  align(center, [#figure(table(
    columns: (30%, 30%),
    table.header([_MPI Processes_], [_OpenMP Threads_]),
    [2], [32],
    [4], [16],
    [8], [8],
    [16], [4],
    [32], [2],
    [64], [1],
  ), caption: [Hybrid MPI and OpenMP configurations],) <tbl:hybrid-configurations>])
}

All timings in the following sections consider the execution time after having read the dataset from file.

== Evaluation metrics
The performance of the developed implementations has been evaluated in terms of execution time, speedup, and efficiency. Both strong scalability and weak scalability have been assessed. More specifically, configurations in @tab:weak-scalability-configurations have been utilized to evaluate weak scalability.

//These metrics are defined as follows:
// - Serial execution time ($T_S$): the time taken to execute the algorithm on a single processor;
// - Parallel execution time ($T_P$): the time taken to execute the algorithm on P processors;
// - Speedup ($S_P$): the ratio of serial execution time to parallel execution time, defined as $ S_P = T_S / T_P $
// - Efficiency ($E_P$): the ratio of speedup to the number of processors, defined as $ E_P = S_P / P $

// Strong scalability is evaluated by measuring whether efficiency remains constant while keeping the problem size fixed and increasing the number of processors.

// Conversely, weak scalability is assessed by measuring whether efficiency remains constant by increasing the problem size proportionally to the number of processors. More specifically, the following configurations are utilized to evaluate weak scalability:

#let series = (
  "A": ((2, 256), (4, 512), (8, 1024)),
  "B": ((4, 256), (8, 512), (16, 1024)),
  "C": ((8, 256), (16, 512), (32, 1024)),
  "D": ((16, 256), (32, 512), (64, 1024)),
)

#figure(
  table(
    columns: (0.5fr, 1fr, 1fr, 1fr),
    table.header([_Series_], table.cell(align: left, [_Configurations (CPUs, Problem Size)_], colspan: 3)),
    table.header([], [_Step 1_], [_Step 2_], [_Step 3_]),
    ..series
      .pairs()
      .map(
        ((series_name, configs)) => {
          (
            series_name,
            configs.map(
              it => str(it.at(0)) + ", " + str(it.at(1)),
            ),
          )
        },
      )
      .flatten(),
  ),
  caption: [Configurations used for weak scalability evaluation],
) <tab:weak-scalability-configurations>

== Results and discussion
Results from the performance and scalability analysis of the developed parallel @gto implementations are presented and discussed in the following subsections.

=== MPI @im
@tbl:mpi-im-ring-timings and @tbl:mpi-im-hypercube-timings report the execution timings for the @mpi @im implementation using Ring and Hypercube topologies, respectively.

#let mpi-im-timings = json(data-path + "mpi_island/mpi_island_timings.json")
#let mpi-im-ring-timings = mpi-im-timings.ring

#mpi-exec-timings-table(
  mpi-im-ring-timings,
  [MPI @im execution timings (s) - Ring topology],
  lbl: "tbl:mpi-im-ring-timings",
)

#let mpi-im-hypercube-timings = mpi-im-timings.hypercube

#mpi-exec-timings-table(
  mpi-im-hypercube-timings,
  [MPI @im execution timings (s) - Hypercube topology],
  lbl: "tbl:mpi-im-hypercube-timings",
)
==== Speedup
As shown in @fig:mpi-im-speedup-ring and @fig:mpi-im-speedup-hypercube, the speedup achieved by the @mpi @im implementation is almost linear for both Ring and Hypercube topologies; this result is likely to be attributed to the low communication overhead of the algorithm, which only requires limited-size messages to be exchanged between islands only every 100 iterations.

As expected, the Ring topology exhibits slightly better speedup compared to the Hypercube topology: the former requires each island to communicate with only one neighbor, while the latter involves an increasing number of connections as the number of islands grows, leading to higher communication overhead.

#graph(
  plots-path + "mpi_island/mpi-island-model-speedup-ring.png",
  [MPI @im speedup plot for Ring topology],
  lbl: "fig:mpi-im-speedup-ring",
)

#graph(
  plots-path + "mpi_island/mpi-island-model-speedup-hypercube.png",
  [MPI @im speedup plot for Hypercube topology],
  lbl: "fig:mpi-im-speedup-hypercube",
)

==== Efficiency
For what concerns efficiency, the Ring topology initially shows a more stable and constant behaviour with respect to the Hypercube topology, as depicted in @fig:mpi-im-efficiency-ring and @fig:mpi-im-efficiency-hypercube. However, over 16 processors both topologies experience a significant drop in efficiency. Overall, the Hypercube topology demonstrates a constantly decreasing efficiency as the number of processors increases. Again, this behaviour is likely due to the higher communication overhead introduced by the Hypercube topology compared to the Ring topology.
The implementations are therefore strongly scalable only up to 16 processors for both topologies.

#graph(
  plots-path + "mpi_island/mpi-island-model-efficiency-ring.png",
  [MPI @im efficiency plot for Ring topology],
  lbl: "fig:mpi-im-efficiency-ring",
)

#graph(
  plots-path + "mpi_island/mpi-island-model-efficiency-hypercube.png",
  [MPI @im efficiency plot for Hypercube topology],
  lbl: "fig:mpi-im-efficiency-hypercube",
)

==== Weak scalability
@fig:mpi-im-weak-scalability-ring and @fig:mpi-im-weak-scalability-hypercube show the weak scalability results for the @mpi @im implementation using Ring and Hypercube topologies, respectively. The weak scalability trends for the pack placement strategy appear to be relatively stable for both topologies, with only a slight decrease in efficiency as the number of processors and problem size increase. Conversely, the scatter placement strategy exhibits a more pronounced decline in efficiency, particularly for the Hypercube topology. Clearly, the increased communication overhead associated with the scatter strategy negatively impacts scalability, especially in the Hypercube configuration where each island must communicate with multiple neighbors.

#graph(
  plots-path + "mpi_island/mpi-island-model-weak-scalability-ring.png",
  [MPI @im weak scalability plot for Ring topology],
  lbl: "fig:mpi-im-weak-scalability-ring",
)

#graph(
  plots-path + "mpi_island/mpi-island-model-weak-scalability-hypercube.png",
  [MPI @im weak scalability plot for Hypercube topology],
  lbl: "fig:mpi-im-weak-scalability-hypercube",
)

=== MPI @ms
@tbl:mpi-ms-timings reports the execution timings for the @mpi @ms implementation.

#let mpi-ms-timings = json(data-path + "mpi_master_slave/mpi_master_slave_timings.json")

#mpi-exec-timings-table(
  mpi-ms-timings,
  [MPI @ms execution timings (s)],
  lbl: "tbl:mpi-ms-timings",
)

==== Speedup
Quite surprisingly, the speedup achieved by the @mpi @ms implementation, illustrated in @fig:mpi-ms-speedup, is super-linear for lower processor counts. This behaviour might be attributed to cache effects: smaller @subpop:pl are assigned to each processor in the parallel implementation with respect to the serial version, allowing the data to fit better into the processor's cache, thus reducing memory access times @Ristov2016SuperlinearSpeedup.

However, while speedup for less than 32 is super-linear, as shown in @fig:mpi-ms-speedup, a marked decline is observed when executing the algorithm on 32 and 64 processors. This decrease can be attributed to the significant communication overhead introduced by the master-slave architecture, where the master process becomes a bottleneck as the number of slave processes increases.

#graph(
  plots-path + "mpi_master_slave/mpi-master-slave-speedup.png",
  [MPI @ms speedup plot],
  lbl: "fig:mpi-ms-speedup",
)

==== Efficiency
The efficiency plot in @fig:mpi-ms-efficiency further confirms the observations made in the previous paragraph. Efficiency is initially high for lower processor counts but drops sharply as the number of processors increases beyond 16. Because of this trend, the @mpi @ms implementation is not strongly scalable for the tested configurations.

#graph(
  plots-path + "mpi_master_slave/mpi-master-slave-efficiency.png",
  [MPI @ms efficiency plot],
  lbl: "fig:mpi-ms-efficiency",
)

==== Weak scalability
@fig:mpi-ms-weak-scalability presents the weak scalability results for the @mpi @ms implementation. While series A and B maintain relatively stable efficiency, series C and D show constantly decreasing efficiency as the number of processors and problem size increase. This trend indicates that the master-slave architecture struggles to maintain efficiency under increased load, rendering the implementation non-weakly scalable.

#graph(
  plots-path + "mpi_master_slave/mpi-master-slave-weak-scalability.png",
  [MPI @ms weak scalability plot],
  lbl: "fig:mpi-ms-weak-scalability",
)

=== Hybrid
@tbl:hybrid-im-ring-timings and @tbl:hybrid-im-hypercube-timings report the execution timings for the hybrid @mpi and @omp @im implementation using Ring and Hypercube topologies, respectively. The results indicate that the hybrid implementation generally outperforms the pure @mpi version, particularly with larger population sizes and higher thread counts. The shared memory parallelism seems to equally benefit both topologies in terms of execution time.

@tbl:hybrid-ms-timings reports the execution timings for the hybrid @mpi and @omp @ms implementation. In terms of running time, the hybrid approach demonstrates improved performance exclusively for runs with 2 and 4 MPI processes, which are coupled with 32 and 16 OpenMP threads, respectively. For configurations with a higher number of MPI processes, shared memory parallelism negatively impacts performance; this result is sensible, as most likely the overhead introduced by managing few threads per process outweighs the benefits of parallel execution in those specific configurations.

#let hybrid-im-ring-comparison = csv(data-path + "island_ring_comparison.csv")

#hybrid-exec-timings-table(
  hybrid-im-ring-comparison,
  [Hybrid MPI and OpenMP @im execution timings (s) - Ring topology],
  lbl: "tbl:hybrid-im-ring-timings",
)

#let hybrid-im-hypercube-comparison = csv(data-path + "island_hypercube_comparison.csv")

#hybrid-exec-timings-table(
  hybrid-im-hypercube-comparison,
  [Hybrid MPI and OpenMP @im execution timings (s) - Hypercube topology],
  lbl: "tbl:hybrid-im-hypercube-timings",
)

#let hybrid-ms-timings = csv(data-path + "master_slave_comparison.csv")

#hybrid-exec-timings-table(
  hybrid-ms-timings,
  [Hybrid MPI and OpenMP @ms execution timings (s)],
  lbl: "tbl:hybrid-ms-timings",
)

For the sake of brevity, speedup, efficiency, and weak scalability plots for the @im are provided for the Ring topology only; the Hypercube topology exhibits similar trends.

==== Speedup
@fig:hybrid-im-speedup-ring illustrates the speedup achieved by the hybrid @mpi and @omp @im implementation. The speedup is super-linear for lower processor counts, however it plateaues as the number of processors increases after 16 and seems to become sublinear at 64 processors. A similar behaviour is observed for the hybrid @mpi and @omp @ms implementation in @fig:hybrid-ms-speedup, where speedup is super-linear up to 16 processors but then declines for higher processor counts.

This behaviour might be tied to the fact that the configurations tested with higher number of processors also have a lower number of OpenMP threads, which most likely limit the benefits of shared memory parallelism.

#graph(
  plots-path + "hybrid_island/hybrid-island-model-speedup-ring.png",
  [Hybrid MPI and OpenMP @im speedup plot for Ring topology],
  lbl: "fig:hybrid-im-speedup-ring",
)

#graph(
  plots-path + "hybrid_master_slave/hybrid-master-slave-speedup.png",
  [Hybrid MPI and OpenMP @ms speedup plot],
  lbl: "fig:hybrid-ms-speedup",
)

==== Efficiency
@fig:hybrid-im-efficiency-ring  and @fig:hybrid-ms-efficiency shows the efficiency of the hybrid @im with Ring topology and @ms implementation. Both graphs show a steep decline in efficiency as the number of processors increases; similarly to the speedup plot, this trend could be influenced by the reduced number of OpenMP threads in configurations with more processors, which may hinder the overall parallel performance.
Because of this trend, neither hybrid implementation appears to be strongly scalable for the tested configurations.

#graph(
  plots-path + "hybrid_island/hybrid-island-model-efficiency-ring.png",
  [Hybrid MPI and OpenMP @im efficiency plot for Ring topology],
  lbl: "fig:hybrid-im-efficiency-ring",
)
#graph(
  plots-path + "hybrid_master_slave/hybrid-master-slave-efficiency.png",
  [Hybrid MPI and OpenMP @ms efficiency plot],
  lbl: "fig:hybrid-ms-efficiency",
)

==== Weak scalability
@fig:hybrid-im-weak-scalability-ring  and @fig:hybrid-ms-weak-scalability present the weak scalability results for the hybrid @im and @ms implementations. Efficiency remains relatively stable for all configurations, showing only a slight decrease as the number of processors and problem size increase, thus this implementation can be loosely considered as weakly scalable. Furthermore, the hybrid implementations appears to perform better than the pure @mpi ones in terms of weak scalability.

#graph(
  plots-path + "hybrid_island/hybrid-island-model-weak-scalability-ring.png",
  [Hybrid MPI and OpenMP @im weak scalability plot for Ring topology],
  lbl: "fig:hybrid-im-weak-scalability-ring",
)
#graph(
  plots-path + "hybrid_master_slave/hybrid-master-slave-weak-scalability.png",
  [Hybrid MPI and OpenMP @ms weak scalability plot],
  lbl: "fig:hybrid-ms-weak-scalability",
)
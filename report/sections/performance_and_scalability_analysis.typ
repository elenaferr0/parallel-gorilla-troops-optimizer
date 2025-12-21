#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#show: init-glossary.with(defs)

#let plots-path = "../imgs/plots/"
#let data-path = "../data/"

// Helper to create exec timings tables
#let exec-timings-table(timings, caption, lbl: none) = [
  #figure(
    table(
      columns: 4,
      table.header([CPUs/Problem Size], "256", "512", "1024"),
      ..timings
        .pairs()
        .map(
          ((cpus, timings)) => {
            (
              cpus,
              ..timings
                .pairs()
                .map(
                  ((size, time)) => str(time),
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

#let placeholder(caption, lbl: str) = align(
  center,
  [
    #figure(
      rect(width: 80%, height: 150pt, caption, fill: yellow),
      caption: caption,
    )
    #label(lbl)
  ],
)

#let graph(image_path, caption, lbl: str) = [
  #figure(
    image(image_path, width: 85%),
    caption: caption,
  )
  #label(lbl)
]

= Perfomance and scalability analysis
This section presents the experimental setup and the results of the performance and scalability analysis of the parallel @gto implementations described in the previous sections.

== Experimental setup
// talk about which params (e.g. PBS parameters) have been used for the runs

== Evaluation metrics
The performance of the developed implementations is evaluated in terms of execution time, speedup, and efficiency. Both strong scalability and weak scalability are assessed. These metrics are defined as follows:
- Serial execution time ($T_S$): the time taken to execute the algorithm on a single processor;
- Parallel execution time ($T_P$): the time taken to execute the algorithm on P processors;
- Speedup ($S_P$): the ratio of serial execution time to parallel execution time, defined as $ S_P = T_S / T_P $
- Efficiency ($E_P$): the ratio of speedup to the number of processors, defined as $ E_P = S_P / P $

Strong scalability is evaluated by measuring whether efficiency remains constant while keeping the problem size fixed and increasing the number of processors.

Weak scalability is assessed by measuring whether efficiency remains constant by increasing the problem size proportionally to the number of processors.

== Results and discussion


=== MPI @im
#let mpi-im-timings = json(data-path + "mpi_island/mpi_island_timings.json")
#let mpi-im-ring-timings = mpi-im-timings.ring
#mpi-im-ring-timings

#let mpi-im-ring-timings = (
  "1": ("256": (scatter: 0, pack: 0), "512": (scatter: 0, pack: 0), "1024": (scatter: 0, pack: 0)),
  // "2": ("256": 0, "512": 0, "1024": 0),
  // "4": ("256": 0, "512": 0, "1024": 0),
  // "8": ("256": 0, "512": 0, "1024": 0),
  // "16": ("256": 0, "512": 0, "1024": 0),
  // "32": ("256": 0, "512": 0, "1024": 0),
  // "64": ("256": 0, "512": 0, "1024": 0),
)

#exec-timings-table(
  mpi-im-ring-timings,
  [MPI @im execution timings (s) - Ring topology],
  lbl: "tbl:mpi-im-ring-timings",
)

#let mpi-im-hypercube-timings = (
  "1": ("256": 0, "512": 0, "1024": 0),
  "2": ("256": 0, "512": 0, "1024": 0),
  "4": ("256": 0, "512": 0, "1024": 0),
  "8": ("256": 0, "512": 0, "1024": 0),
  "16": ("256": 0, "512": 0, "1024": 0),
  "32": ("256": 0, "512": 0, "1024": 0),
  "64": ("256": 0, "512": 0, "1024": 0),
)

#exec-timings-table(
  mpi-im-hypercube-timings,
  [MPI @im execution timings (s) - Hypercube topology],
  lbl: "tbl:mpi-im-hypercube-timings",
)
==== Speedup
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

==== Strong scalability
// Each figure will have 3 curves, one for each problem size.
// x axis = number of CPUs
// y axis = efficiency
#graph(
  plots-path + "mpi_island/mpi-island-model-strong-scalability-ring.png",
  [MPI @im strong scalability on different problem sizes for Ring topology],
  lbl: "fig:mpi-im-strong-scalability-ring",
)

#graph(
  plots-path + "mpi_island/mpi-island-model-strong-scalability-hypercube.png",
  [MPI @im strong scalability on different problem sizes for Hypercube topology],
  lbl: "fig:mpi-im-strong-scalability-hypercube",
)

==== Weak scalability
/*
// Take efficiency values of:
| Series Index | Step 1 (Low DIM) | Step 2 (Medium DIM) | Step 3 (High DIM) |
| :---: | :---: | :---: | :---: |
| **Series A** | (2 cores, DIM 512) | (4 cores, DIM 1024) | (8 cores, DIM 2048) |
| **Series B** | (4 cores, DIM 512) | (8 cores, DIM 1024) | (16 cores, DIM 2048) |
| **Series C** | (8 cores, DIM 512) | (16 cores, DIM 1024) | (32 cores, DIM 2048) |
| **Series D** | (16 cores, DIM 512) | (32 cores, DIM 1024) | (64 cores, DIM 2048) |
*/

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
#let mpi-ms-timings = (
  "1": ("256": 0, "512": 0, "1024": 0),
  "2": ("256": 0, "512": 0, "1024": 0),
  "4": ("256": 0, "512": 0, "1024": 0),
  "8": ("256": 0, "512": 0, "1024": 0),
  "16": ("256": 0, "512": 0, "1024": 0),
  "32": ("256": 0, "512": 0, "1024": 0),
  "64": ("256": 0, "512": 0, "1024": 0),
)

#exec-timings-table(
  mpi-ms-timings,
  [MPI @ms execution timings (s)],
  lbl: "tbl:mpi-ms-timings",
)

==== Speedup
#graph(
  plots-path + "mpi_master_slave/mpi-master-slave-speedup.png",
  [MPI @ms speedup plot],
  lbl: "fig:mpi-ms-speedup",
)

==== Efficiency
#graph(
  plots-path + "mpi_master_slave/mpi-master-slave-efficiency.png",
  [MPI @ms efficiency plot],
  lbl: "fig:mpi-ms-efficiency",
)

==== Strong scalability
#graph(
  plots-path + "mpi_master_slave/mpi-master-slave-strong-scalability.png",
  [MPI @ms strong scalability on different problem sizes],
  lbl: "fig:mpi-ms-strong-scalability",
)

==== Weak scalability
#graph(
  plots-path + "mpi_master_slave/mpi-master-slave-weak-scalability.png",
  [MPI @ms weak scalability plot],
  lbl: "fig:mpi-ms-weak-scalability",
)

=== Hybrid MPI and OpenMP @im
#let hybrid-im-ring-timings = (
  "1": ("256": 0, "512": 0, "1024": 0),
  "2": ("256": 0, "512": 0, "1024": 0),
  "4": ("256": 0, "512": 0, "1024": 0),
  "8": ("256": 0, "512": 0, "1024": 0),
  "16": ("256": 0, "512": 0, "1024": 0),
  "32": ("256": 0, "512": 0, "1024": 0),
  "64": ("256": 0, "512": 0, "1024": 0),
)

#exec-timings-table(
  hybrid-im-ring-timings,
  [Hybrid MPI and OpenMP @im execution timings (s) - Ring topology],
  lbl: "tbl:hybrid-im-ring-timings",
)

#let hybrid-im-hypercube-timings = (
  "1": ("256": 0, "512": 0, "1024": 0),
  "2": ("256": 0, "512": 0, "1024": 0),
  "4": ("256": 0, "512": 0, "1024": 0),
  "8": ("256": 0, "512": 0, "1024": 0),
  "16": ("256": 0, "512": 0, "1024": 0),
  "32": ("256": 0, "512": 0, "1024": 0),
  "64": ("256": 0, "512": 0, "1024": 0),
)

#exec-timings-table(
  hybrid-im-hypercube-timings,
  [Hybrid MPI and OpenMP @im execution timings (s) - Hypercube topology],
  lbl: "tbl:hybrid-im-hypercube-timings",
)

// ==== Strong scalability
// #placeholder(
//   [Hybrid MPI and OpenMP @im strong scalability plot for Ring topology],
//   lbl: "fig:hybrid-im-strong-scalability-ring",
// )
// #placeholder(
//   [Hybrid MPI and OpenMP @im strong scalability plot for Hypercube topology],
//   lbl: "fig:hybrid-im-strong-scalability-hypercube",
// )

// ==== Efficiency
// #placeholder(
//   [Hybrid MPI and OpenMP @im efficiency plot for Ring topology],
//   lbl: "fig:hybrid-im-efficiency-ring",
// )
// #placeholder(
//   [Hybrid MPI and OpenMP @im efficiency plot for Hypercube topology],
//   lbl: "fig:hybrid-im-efficiency-hypercube",
// )

// ==== Weak scalability
// #placeholder(
//   [Hybrid MPI and OpenMP @im weak scalability plot for Ring topology],
//   lbl: "fig:hybrid-im-weak-scalability-ring",
// )
// #placeholder(
//   [Hybrid MPI and OpenMP @im weak scalability plot for Hypercube topology],
//   lbl: "fig:hybrid-im-weak-scalability-hypercube",
// )

=== Hybrid MPI and OpenMP @ms
#let hybrid-ms-timings = (
  "1": ("256": 0, "512": 0, "1024": 0),
  "2": ("256": 0, "512": 0, "1024": 0),
  "4": ("256": 0, "512": 0, "1024": 0),
  "8": ("256": 0, "512": 0, "1024": 0),
  "16": ("256": 0, "512": 0, "1024": 0),
  "32": ("256": 0, "512": 0, "1024": 0),
  "64": ("256": 0, "512": 0, "1024": 0),
)

#exec-timings-table(
  hybrid-ms-timings,
  [Hybrid MPI and OpenMP @ms execution timings (s)],
  lbl: "tbl:hybrid-ms-timings",
)

// ==== Strong scalability
// #placeholder([Hybrid MPI and OpenMP @ms strong scalability plot], lbl: "fig:hybrid-ms-strong-scalability")

// ==== Efficiency
// #placeholder([Hybrid MPI and OpenMP @ms efficiency plot], lbl: "fig:hybrid-ms-efficiency")

// ==== Weak scalability
// #placeholder([Hybrid MPI and OpenMP @ms weak scalability plot], lbl: "fig:hybrid-ms-weak-scalability")

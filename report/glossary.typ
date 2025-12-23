#import "@preview/glossy:0.9.0": *

#let defs = (
    gto: (
      short: "GTO",
      long: "Gorilla Troops Optimizer",
      description: "A nature-inspired meta-heuristic optimization algorithm",
      // Optional: Override automatic pluralization
    ),
    mpi: (
      short: "MPI",
      long: "Message Passing Interface",
      description: "A standardized and portable message-passing system designed to function on parallel computing architectures",
    ),
    omp: (
      short: "OpenMP",
      description: "An application programming interface that supports multi-platform shared memory multiprocessing programming in C, C++, and Fortran",
    ),
    im: (
      short: "Island Model",
    ),
    ms: (
      short: "Master-Slave Model",
    ),
    ea: (
      short: "EA",
      long: "Evolutionary Algorithm",
      short-plural: "EAs",
      long-plural: "Evolutionary Algorithms"
    ),
    subpop: (
      short: "sub-population",
      plural: "sub-populations"
    ),
    mgm: (
      short: "Multi-Group Merge Model",
    ),
    mgc: (
      short: "Multi-Group Competition Model",
    ),
    hpc: (
      short: "HPC",
      long: "High-Performance Computing",
    ),
)

#show: init-glossary.with(defs)

#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#import "@preview/glossy:0.9.0": *

#show: init-glossary.with(defs)


= Introduction
// An accurate description of the assigned project should
// be provided, including analysis of the sequential algorithm that solves the problem addressed in the project.

// Pseudo-code, examples, graphs, figures, application instances etc. may be provided.

// - Optimization
// - Heuristics and meta-heuristics and nature-inspired meta-heuristics
// - GTO:
//   - inspiration
//   - main mechanisms
//   - how it performed
//   - in this paper we investigate if a parallel implementation of GTO can further improve its performance
//   - the sequential algorithm
//   - include a flow-chart


Optimization is a branch of mathematics and computer science focused on finding the best possible solution to a given problem, by maximizing or minimizing a given objective function. It finds applications in numerous fields, such as logistics, economics and engineering. Traditional optimization techniques are capable of finding the overall best solution; however, their execution time is often intractable for large real-life problems.

For this reason, heuristic techniques have emerged as an alternative: these methods indeed trade-off precision of the solution for speed, thus providing approximate results within a reasonable timeframe. Meta-heuristics, in particular, are higher-level heuristic strategies that only define a set of rules to explore the search space of solutions, without requiring any assumption on the objective function. They are indeed applicable to any optimization problem and constitute a powerful and flexible alternative to traditional methods. Several meta-heuristic techniques draw inspiration from natural processes or animals' movement patterns.

Differently from exact algorithms, where mathematical techniques are employed to guarantee convergence to the optimal solution, meta-heuristics need to balance between exploration, that is the ability to investigate different areas of the search space, and exploitation, namely the ability to refine solutions in promising areas.

The @gto is a nature-inspired meta-heuristic algorithm proposed by Abdollahzadeh et al. that mimics the social behavior and movement patterns of gorillas in the wild @Abdollahzadeh2021GTO. Given that this algorithm evolves a population of candidate solutions over several iterations, it is well-suited for parallelization. For this reason, in this paper different parallelization strategies of the @gto are investigated and evaluated in terms of scalability and efficiency.

The main contributions of this work can be summarized as follows:
- An @mpi\-based implementation that utilizes the master-slave communication paradigm;
- An @mpi and @omp based implementation that extends the master-slave model with hybrid parallelization;
- An @mpi\-based implementation that leverages the island model communication scheme, with two different topologies: ring and hypercube;
- An @mpi and @omp based implementation that combines the island model with hybrid parallelization.

This work is based on the serial implementation of the @gto proposed by the original paper's authors @Abdollahzadeh2021SerialCode.
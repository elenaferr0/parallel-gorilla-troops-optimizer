#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs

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


Optimization is the process of finding the best solution to a problem by maximizing or minimizing an objective function; traditional optimization techniques can identify the optimal solution but often require intractable execution times for large-scale real-world problems.

Heuristic methods have emerged as an alternative, sacrificing solution precision for computational speed to deliver approximate results within reasonable timeframes. Meta-heuristics, in particular, are high-level strategies that define rules for exploring the solution search space without assumptions about the objective function. They are applicable to any optimization problem and offer a powerful, flexible alternative to traditional methods. Many meta-heuristic techniques draw inspiration from natural processes or animal movement patterns.

In contrast to exact algorithms, which employ mathematical techniques to ensure convergence to the optimal solution, meta-heuristics must balance exploration—the ability to investigate diverse areas of the search space—and exploitation—the capacity to refine solutions in promising regions.

The @gto is a nature-inspired meta-heuristic algorithm proposed by Abdollahzadeh et al. that mimics the social behavior and movement patterns of gorillas in the wild @Abdollahzadeh2021GTO. Given that this algorithm evolves a population of candidate solutions over several iterations, it is well-suited for parallelization. For this reason, in this paper different parallelization strategies of the @gto are investigated and evaluated in terms of scalability and efficiency.

This work presents two parallel implementations of the @gto using @mpi and hybrid @mpi and @omp paradigms starting from the serial implementation of the @gto proposed by the original paper's authors @Abdollahzadeh2021SerialCode. 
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


Optimization is a branch of mathematics and computer science focused on finding the best possible solution to a given problem, by maximizing or minimizing a given objective function. It finds applications in numerous fields, such as logistics, economics and engineering. Traditional optimization techniques are capable of finding the overall best solution; however, their execution time is often intractable for large real-life problems. For this reason, heuristic techniques have emerged as an alternative: these methods indeed trade-off precision of the solution for speed, thus providing approximate results within a reasonable timeframe. Meta-heuristics, in particular, are higher-level heuristic strategies that only define a set of rules to explore the search space of solutions, without requiring any assumption on the objective function. They are indeed applicable to any optimization problem and constitute a powerful and flexible alternative to traditional methods. Several meta-heuristic techniques draw inspiration from natural processes or animals' movement patterns.
Differently from exact algorithms, where mathematical techniques are employed to guarantee convergence to the optimal solution, meta-heuristics need to balance between exploration - the ability to investigate different areas of the search space - and exploitation - the ability to refine solutions in promising areas.

The @gto is a nature-inspired meta-heuristic technique that mimics the social behaviour and movement patterns of gorillas in the wild @Abdollahzadeh2021GTO. The @gto algorithm leverages five different operators, each mimicking a specific behaviour or movement.
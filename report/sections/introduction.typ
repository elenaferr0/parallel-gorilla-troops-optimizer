#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#import "@preview/fletcher:0.5.8" as fletcher: diagram, edge, node
#import fletcher.shapes: *

#show: init-glossary.with(defs)

#let blob(pos, label, tint: white, ..args) = node(
  pos,
  align(center, label),
  width: 28mm,
  fill: tint.lighten(60%),
  stroke: 1pt + tint.darken(20%),
  corner-radius: 5pt,
  ..args,
)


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

The @gto is a nature-inspired meta-heuristic algorithm that mimics the social behavior and movement patterns of gorillas in the wild @Abdollahzadeh2021GTO. Each gorilla troop is guided by an adult male leader, dubbed a _silverback_, who plays a crucial role in the group's decision-making process. In the context of this algorithm, the silverback represents the best solution found in each iteration.

The proposed @gto approach evolves a set of candidate solutions, each metaphorically representing a gorilla, by applying five operators that imitate these animals' actions. Two operators are used in the exploitation phase, while the other three are used in the exploration phase.

@fig:gto-flow-chart illustrates the overall flow of the @gto algorithm. 
// TODO: describe flow

#{
  set text(size: 0.85em)

  [
    #figure(
      align(left, diagram(
        spacing: 10pt,
        cell-size: (8mm, 10mm),
        edge-stroke: 1pt,
        edge-corner-radius: 5pt,
        mark-scale: 70%,
        // debug: true,
        label-size: 0.85em,
        blob((0, 0), [Start], tint: yellow, shape: pill),
        edge("-|>"),
        blob((0, 0.8), [Initialize problem], tint: green, shape: rect),
        edge("-|>"),
        blob((0, 1.6), [Update silverback], tint: gray, shape: rect),
        edge("-|>"),
        blob((0, 2.5), [reached max iters?], tint: purple, shape: diamond),
        edge("-|>", label: "No"),
        blob((0, 3.4), [Exploration phase], tint: orange, shape: rect),
        edge("-|>"),
        blob((0, 4.2), [Update silverback], tint: gray, shape: rect),
        edge("-|>"),
        blob((0, 5.0), [Exploitation phase], tint: blue, shape: rect),
        edge("-|>"),
        blob((0, 5.8), [Update silverback], tint: gray, shape: rect),
        edge((0, 5.8), (1.5, 5.8), "u", (1.5, 2.5), "l", "-|>"),
        edge("-|>"),
        blob((0, 6.7), [Return best gorilla], tint: maroon, shape: rect),
        edge("-|>"),
        edge((0, 2.5), (-1.5, 2.5), "d", (-1.5, 6.7), "r", "-|>", label: "Yes"),
        blob((0, 7.5), [Stop], tint: yellow, shape: pill),
      )),
      caption: [@gto flow chart.],
    ) <fig:gto-flow-chart>
  ]
}

#{
  set text(size: 0.85em)

  [
    #figure(
      align(left, diagram(
        spacing: 10pt,
        cell-size: (8mm, 10mm),
        edge-stroke: 1pt,
        edge-corner-radius: 5pt,
        mark-scale: 70%,
        // debug: true,
        label-size: 0.85em,

        blob((0, 0), [Follow the silverback], tint: green, shape: rect),
        edge("<|-", label: [$C >= W$], label-side: left),
        blob((0, 1.5), [Exploitation], tint: yellow, shape: pill),
        edge("-|>", label: $C < W$, label-side: left),
        blob((0, 3), [Competition for adult females], tint: green, shape: rect),

        edge((0, 1.5), (2.3, 1.5), "-|>", label-side: left, shift: 5pt),
        edge((2.3, 1.5), (0, 1.5), "-|>", label-side: left, shift: 5pt),

        blob((2.3, 0), [Migrate to unknown places], tint: green, shape: rect),
        edge("<|-", label: [$"rand" < "p"$], label-side: left),

        blob((2.3, 1.5), [Exploration], tint: yellow, shape: pill),

        edge("-|>", label: $"rand" < 0.5$, label-side: right),
        blob((1.6, 3), [Migrate around known places], tint: green, shape: rect),

        edge((2.3, 1.5), (2.9, 3), "-|>", label: $"rand" >= 0.5$, label-side: left),
        blob((2.9, 3), [Move to the other gorilla], tint: green, shape: rect),
      )),
      caption: [Exploration and exploitation operators of @gto],
    ),
    #label("fig:exploration-and-exploitation")
  ]
}

#import "@preview/fletcher:0.5.8" as fletcher: diagram, edge, node
#import fletcher.shapes: *

#import "@preview/algorithmic:1.0.7"
#import algorithmic: algorithm-figure

#import "../utils.typ": formatted-algo, GrayedLineComment
#import "../glossary.typ": defs
#import "@preview/glossy:0.9.0": *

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

= Background
This section provides an overview of the @gto algorithm, including its inspiration, main mechanisms, and serial implementation.

The @gto algorithm evolves a set of candidate solutions, each metaphorically representing a gorilla, for a predefined number of iterations. Each gorilla troop is guided by an adult male leader, dubbed the _silverback_, who plays a crucial role in the group's decision-making process. Analogously, in the context of this algorithm the silverback represents the best solution found in each iteration.

Each iteration consists of an exploration phase and an exploitation phase that aim to enhance the diversity of solutions and refine the best ones, respectively. Five different operators define rules to perturb the candidate solutions in a way that reflects gorillas' actions in the wild; these are detailed in the following subsections.

== Notation
Throughout this paper the following notation is used:
- $t$ represents the current iteration number and $T$ is the maximum number of iterations;
- $X (t)$ is the position vector of gorillas in iteration $t$;
- $G X (t + 1)$ is the gorilla candidate position vector in iteration $t + 1$. These will replace the current positions $X (t)$ if they yield better fitness values;
- $U(a, b)$ denotes a number drawn from a uniform distribution in the range $[a, b]$;
- $U B$ and $L B$ are the upper and lower bounds of the search space;
- $r_i$ are random numbers drawn from $U(0, 1)$;
- $l$ is a random number drawn from $U(-1, 1)$;
- $X_r$ and $G X_r$ are a randomly drawn solution and a randomly drawn candidate solution, respectively;
- $C$, $L$ and $H$ are computed according to @eq:explr-c, and @eq:explr-l and @eq:explr-h. 

#linebreak()

$C$ controls the balance between exploration and exploitation. It decreases linearly over time, shifting the algorithm's focus from exploration to exploitation as iterations progress. It is multiplied by a scaling factor $F$ that introduces randomness in the transition between the two phases. It is computed as follows:

$ C = F times (1 - t / T) $ <eq:explr-c>

$
  F = cos(2 times r_4) + 1
$

$L$ represents the idea that a young silverback may make erratic or inexperienced decisions early on, but over time, their leadership achieves better stability and experience. It is computed as follows:

$
  L = C times l
$ <eq:explr-l>

Finally, $H$ is utilized during the exploration phase to simulate a gorilla's migration toward a location they already visited. It is computed as follows:

$
  H = U(-C, C) times X(t)
$ <eq:explr-h>

== Exploration phase <sec:explr-phase>
Three operators are utilized in the exploration phase, each simulating a different gorilla behavior: migrate to unknown places, migrate around known places, and move to other gorillas. The choice of which to apply is made probabilistically: a random number is drawn uniformly in the range [0, 1] and compared to a parameter _p_ set to $0.03$ in Abdollahzadeh's implementation @Abdollahzadeh2021SerialCode:
- _Migrate to unknown places_: applied when $U(0, 1) < p$
$ G X (t + 1) = (U B - L B) times r_1 + L B $ <eq:explr-migrate-unknown>
- _Migrate around known places_: applied when $U(0, 1) >= 0.5$
$ G X (t + 1) = (r_2 - C) times X_r (t) + L times H $ <eq:explr-migrate-known>
- _Move to other gorillas_: applied when $U(0, 1) < 0.5$
$
  G X (t + 1) = X(t) - L times (L times (X(t) - G X_r (t))) \
  + r_3 times (X(t) - G X_r (t))
$ <eq:explr-move-to-others>


== Exploitation phase <sec:explt-phase>
For the exploitation phase, two operators are defined: following the silverback and competition for adult females. The choice between the two is made by comparing the parameter $C$ defined in @eq:explr-c with a constant $w$, set to $0.8$ in the original paper. If $C >= w$, the first operator is applied; otherwise, the second operator is employed. The two are mathematically defined as follows:
- _Follow the silverback_: applied when $C >= W$
$ G X (t + 1) = L times M times (X (T) - X_"silverback") + X(t) $ <eq:explt-follow-silverback>
where
$
  M = (abs(1/N sum_(i = 1)^N G X_i (t))^g)^(1/g)
$
and
$
  g = 2^L
$
- _Competition for adult females_: applied when $C < W$
$
  G X(i) = X_"silverback" \
  - (X_"silverback" times Q - X(t) times Q) times A
$ <eq:explt-competition-females>

where
$
  Q = 2 times r_5 - 1
$

$
  A = beta times E
$

$
  E = cases(
    N_1 quad U(0, 1) >= 0.5,
    N_2 quad U(0, 1) < 0.5,
  )
$

$Q$ is simulates the impact forces during competition, while $A$ represents the degree of violence in conflicts. $beta$ is a constant set to $3$ in the original paper.
If $U(0, 1) >= 0.5$ $E$ will be equal to random values drawn from the normal distribution and problem dimension, denoted as $N_1$; otherwise, it will be equal to random values drawn from the normal distribution, denoted as $N_2$.

@fig:explr-and-exploitation summarizes the operators employed during both the exploration and exploitation phases.


#{
  set text(size: 0.85em)

  [
    #figure(
      align(center, diagram(
        spacing: 10pt,
        cell-size: (8mm, 10mm),
        edge-stroke: 1pt,
        edge-corner-radius: 5pt,
        mark-scale: 70%,
        // debug: true,
        label-size: 0.85em,

        blob((0.6, 0), [Migrate to unknown places], tint: white, shape: rect, fill: blue.lighten(90%)),
        edge("<|-", label: [$U(0, 1) < p$], label-side: left),

        blob((0.6, 1.5), [Exploration], tint: blue, shape: pill),

        edge("-|>", label: $U(0, 1) < 0.5$, label-side: right),
        blob((0, 3), [Migrate around known places], tint: white, shape: rect, fill: blue.lighten(90%)),

        edge((0.6, 1.3), (1.3, 3), "-|>", label: $U(0, 1) >= 0.5$, label-side: left),
        blob((1.1, 3), [Move to the other gorillas], tint: white, shape: rect, fill: blue.lighten(90%)),

        edge((0.6, 1.5), (2.8, 1.5), "-|>", label-side: left, shift: 5pt),
        edge((2.8, 1.5), (0.6, 1.5), "-|>", label-side: left, shift: 5pt),

        blob((2.8, 0), [Follow the silverback], tint: white, shape: rect, fill: orange.lighten(90%)),
        edge("<|-", label: [$C >= W$], label-side: left),
        blob((2.8, 1.5), [Exploitation], tint: orange, shape: pill),
        edge("-|>", label: $C < W$, label-side: left),
        blob((2.8, 3), [Competition for adult females], tint: white, shape: rect, fill: orange.lighten(90%)),
      )),
      caption: [Exploration and exploitation operators of @gto],
    )
    #label("fig:explr-and-exploitation")
  ]
}

== The serial algorithm
In the initialization phase, gorillas are randomly placed in the search space. Then, the quality of these solutions is determined by computing the objective function for each individual; such value is referred to as _fitness_ or _score_ and is utilized to determine the silverback, i.e. the best solution in the population.

Once the fittest individual has been determined, the iterations loop begins; it sequentially applies the exploration and exploitation operators discussed in @sec:explr-phase and @sec:explt-phase.
The pseudo-code for the implementation of these two phases is provided in @alg:explr-phase and @alg:explt-phase; the code references to the previously introduced equations. Each of these phases is followed by the update of the silverback solution and a group formation operation. The latter consists in constituting new gorilla troops based on the updated positions of the individuals and identifying the new silverback for each troop.


Finally, when the pre-defined number of iterations is reached, the execution stops, returning both the overall best silverback and its position in the search space. @fig:gto-flow-chart illustrates the main steps of the @gto algorithm.

#formatted-algo([#algorithm-figure(
  "Exploration phase",
  vstroke: .5pt + luma(200),
  {
    import algorithmic: *
    Function(
      "Exploration",
      ($X$, $G X$, $L B$, $U B$),
      {
        GrayedLineComment(
          For(
            $i <- 1 "to" N$,
            {
              Assign[$C$][@eq:explr-c]
              Assign[$L$][@eq:explr-l]
              IfElseChain(
                $U(0, 1) < p$,
                GrayedLineComment(
                  Assign[$G X[i]$][@eq:explr-migrate-unknown],
                  "Migrate to unknown places",
                ),
                {
                  IfElseChain(
                    $U(0, 1) >= 0.5$,
                    GrayedLineComment(
                      Assign[$G X[i]$][@eq:explr-migrate-known],
                      "Migrate to known places",
                    ),
                    GrayedLineComment(
                      Assign[$G X[i]$][@eq:explr-move-to-others],
                      "Move to other gorillas",
                    ),
                  )
                },
              )
            },
          ),
          "For each individual",
        )
      },
    )
  },
) <alg:explr-phase>])

#formatted-algo([#algorithm-figure(
    "Exploitation phase",
    vstroke: .5pt + luma(200),
    {
      import algorithmic: *
      Function(
        "Exploitation",
        ($X$, $G X$, $L B$, $U B$),
        {
          GrayedLineComment(
            For(
              $i <- 1 "to" N$,
              {
                IfElseChain(
                  $C >= w$,
                  GrayedLineComment(
                    Assign[$G X[i]$][@eq:explt-follow-silverback],
                    "Follow the silverback",
                  ),
                  GrayedLineComment(
                    Assign[$G X[i]$][@eq:explt-competition-females],
                    "Compete for adult females",
                  ),
                )
              },
            ),
            "For each individual",
          )
        },
      )
    },
  ) <alg:explt-phase>
])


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
        blob((0, 0), [Start], tint: white, shape: pill),
        edge("-|>"),
        blob((0, 0.8), [Initialize problem], tint: white, shape: rect),
        edge("-|>"),
        blob((0, 1.6), [Update silverback], tint: yellow, shape: rect),
        edge("-|>"),
        blob((0, 2.5), [$t < T$], tint: purple, shape: diamond),
        edge("-|>", label: "No"),
        blob((0, 3.4), [Exploration], tint: orange, shape: rect),
        edge("-|>"),
        blob((0, 4.2), [Update silverback], tint: yellow, shape: rect),
        edge("-|>"),
        blob((0, 5), [Group formation], tint: red, shape: rect),
        edge("-|>"),
        blob((0, 5.8), [Exploitation], tint: blue, shape: rect),
        edge("-|>"),
        blob((0, 6.6), [Update silverback], tint: yellow, shape: rect),
        edge("-|>"),
        blob((0,7.4), [Group formation], tint: red, shape: rect),
        edge((0, 7.4), (1.5, 7.4), "u", (1.5, 2.5), "l", "-|>"),
        blob((0, 8.2), [Return best gorilla], tint: green, shape: rect),
        edge("-|>"),
        edge((0, 2.5), (-1.5, 2.5), "d", (-1.5, 8.2), "r", "-|>", label: "Yes"),
        blob((0, 9), [Stop], tint: white, shape: pill),
      )),
      caption: [@gto flow chart.],
    ) <fig:gto-flow-chart>
  ]
}

#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#show: init-glossary.with(defs)
#import "../utils.typ": GrayedComment, GrayedLineComment, formatted-algo

#import "@preview/algorithmic:1.0.7"
#import algorithmic: algorithm-figure

#let data-deps-table(data, caption, lbl) = {
  set table(
    fill: white,
  )
  set table.cell(align: horizon + center)
  [
    #figure(
      table(
        // columns: (1fr, auto, auto, auto, auto, auto, auto, auto),
        columns: (2fr, 1.5fr, 2fr, 0.75fr, 1fr, 1fr),
        table.header(
          table.cell([Variable]),
          table.cell[Line],
          table.cell[Iteration],
          table.cell[R/W],
          table.cell([Loop Carried]),
          table.cell([Type]),
        ),
        ..data
          .map(((var, early, late, carr)) => {
            let type = if early.rw == "R" and late.rw == "W" {
              "anti"
            } else if early.rw == "W" and late.rw == "R" {
              "flow"
            } else {
              "output"
            }

            (
              table.cell(var, rowspan: 2),
              early.lines,
              early.it,
              str(early.rw),
              table.cell(if carr { "Y" } else { "N" }, rowspan: 2),
              table.cell(type, rowspan: 2),
            )
            (
              late.lines,
              late.it,
              str(late.rw),
              table.hline(start: 0, stroke: 0.5pt + black),
            )
          })
          .flatten(),
      ),
      caption: caption,
    ) #label(lbl)
  ]
}

= Parallel design
This section discusses the strategies that have been adopted to implement the parallel @gto algorithm, including a preliminary analysis, two main parallel models from the literature, and the respective hybrid approaches combining distributed and shared memory paradigms.

== Preliminary analysis
The @gto is a population-based algorithm, meaning that a set of solutions is collectively mutated and evolved over several iterations. The iterations loop is inherently sequential, as each generation strictly depends on the previous one's results. However, the evolution of individuals within a single iteration is largely independent, with the exception of comparisons required to identify the silverback and the movement towards other gorillas in the exploration phase, as described in @eq:explr-move-to-others. This characteristic makes the algorithm well-suited for parallelization, as different individuals can be evaluated and updated concurrently without significant interdependencies.

It is also worth noting that the population can be split into different independent @subpop:pl, each maintaining its own silverback; once the entire evolution is terminated, the overall best can be identified by comparing silverbacks from all @subpop:pl.

Furthermore, the computation of the fitness function that evaluates the quality of each individual is also fully-parallelizable, as it does not depend on other individuals' fitness values.

== Parallelization strategies
In the literature, population-based algorithms are frequently parallelized through two main patterns: the @im and the @ms @DubreuilMasterSlave @Shinde2011ParallelizingMOGA.

// hybrid approaches between the two exist

=== @im
The @im is also referred to as a _coarse-grained_ parallelization approach. It runs independent @ea:pl on different computing nodes, each utilizing a distinct @subpop dubbed _island_ @Cao2020ParallelGA. These independent units regularly cooperate by exchanging one or more selected individuals, the so-called migrants, according to a pre-determined communication topology. Once the evolution process is completed, the best individual among all islands is selected as the overall optimal solution. This technique is inspired by the natural evolution of species in isolated environments, where occasional migration allows for diversity to be introduced into populations. Such diversity is beneficial for optimization, as it helps prevent premature convergence to suboptimal solutions and promotes exploration of the solution space.

In the context of the @im, the migration policy defines a set of rules governing the selection, transmission, and integration of migrants between islands. In this work, two different topologies have been implemented: the uni-directional ring and the hypercube, illustrated in @fig:ring and @fig:hypercube, respectively. In the former, each island receives migrants from the preceding one and sends migrants to the subsequent one, in a clock-wise manner. In the latter instead each node sends and receives migrants from nodes whose binary representation differs by exactly one bit. For instance, in a system with 8 islands (3-bit binary representation), island 0 (000) exchanges migrants with islands 1 (001), 2 (010), and 4 (100).

#grid(
  align: bottom,
  columns: (1fr, 1fr),
  inset: 0.5em,
  [
    #figure(image("../imgs/ring.png", width: 60%), caption: "Uni-directional ring topology with 6 islands.")
    #label("fig:ring")
  ],
  [
    #figure(image("../imgs/hypercube.png", width: 70%), caption: "Hypercube topology with 8 islands.")
    #label("fig:hypercube")
  ],
)

Clearly, the hypercube topology requires the number of islands to be a power of 2 and its communication overhead is higher than that of the ring topology; therefore, it is expected that the ring topology will perform slightly better in terms of execution time.

The rationale behind the choice of these two topologies lies in their contrasting characteristics: the ring topology is simple and has low communication overhead; conversely, the hypercube pattern is more complex but might allow for a faster dissemination of good solutions across islands due to its higher connectivity. Thus, in a real-world optimization scenario where the speed of convergence and quality of solutions is critical, the hypercube topology could potentially yield better results despite its increased communication costs.

For what concerns the migration policy, a synchronous approach has been adopted, where all islands exchange migrants at predetermined intervals. At each migration event, the local silverback is selected and sent to the neighboring islands according to the chosen topology. Upon receiving a migrant, each island evaluates its fitness and integrates it into its local population by replacing the worst-performing individual if the migrant exhibits superior fitness.

@alg:mpi-island illustrates the pseudo-code of the @gto algorithm implemented using the @im model with @mpi for inter-process communication. Each process manages its own population and silverback, performing exploration and exploitation independently. Every $M$ iterations, processes exchange their silverbacks.

#algorithm-figure(
  [@gto - MPI @im],
  vstroke: .5pt + luma(200),
  {
    import algorithmic: *
    let Init = Call.with("init")
    let ObjFun = Call.with("objective_function")
    let Exploration = Call.with("exploration")
    let Exploitation = Call.with("exploitation")
    let TransferMigrants = Call.with("transfer_migrants")
    let IntegrateMigrants = Call.with("integrate_migrants")
    let GroupFormation = Call.with("group_formation")
    Function(
      "GTO_MPI_Island",
      ($X$, $L B$, $U B$, $M$),
      {
        Init("")
        Assign(
          $"Silverback", "PopFit"$,
          ObjFun([$X$]),
        )
        GrayedLineComment(
          For(
            $t <- 1 "to" T$,
            {
              Exploration([$X$, $L B$, $U B$])
              Assign(
                $"Silverback", "PopFit"$,
                ObjFun([$X$]),
              )
              GroupFormation([$X$, $"PopFit"$, $"Silverback"$, $L B$, $U B$])
              LineBreak
              Exploitation([$X$, $L B$, $U B$])
              Assign(
                $"Silverback", "PopFit"$,
                ObjFun([$X$]),
              )
              GroupFormation([$X$, $"PopFit"$, $"Silverback"$, $L B$, $U B$])
              LineBreak
              If($t "mod" M == 0$, {
                TransferMigrants([$X$])
                IntegrateMigrants([$X$])
              })
            },
          ),
          "Main evolution loop",
        )
        Assign[$"SilverbackFit"$][$"PopFit"["Silverback"]$]
        Return([$"Silverback"$, $"SilverbackFit"$])
      },
    )
  },
) <alg:mpi-island>

The @im model is regarded to as highly scalable given that communication is infrequent and limited in size, making it suitable to be executed on large-scale distributed systems.

=== @ms
The @ms, also known as a _fine-grained_ parallelization approach, involves a single population managed by a master process, which delegates computationally-expensive tasks to multiple slave nodes @DubreuilMasterSlave. The master process acts as an orchestrator, keeping track of the best global solution found and distributing at each iteration individuals to slave processes for the exploration and exploitation phases; the slave processes do not maintain any state between iterations.

The @ms is more suitable for scenarios where the fitness evaluation is particularly time-consuming, as it allows for a more efficient distribution of this workload across multiple processors. However, the master process can intuitively become a bottleneck with large populations, due to the substantial communication overhead. Being aware of this shortcoming, this work tries to verify that, in the context of the @gto, the @im performs better in terms of efficiency and scalability compared to the @ms.

@alg:ms-master and @alg:ms-slave illustrate the pseudo-code of the @gto algorithm implemented using the @ms with @mpi for inter-process communication. The master process initializes the population and, at each iteration, delegates subsets of individuals to slave processes for the evolution. After receiving back the updated individuals and fitnesses from slaves, the master updates the global silverback. It is important to note that the master process never computes fitness values: it receives them from the slaves and updates the silverback accordingly.

#formatted-algo(
  [
    #algorithm-figure(
      [@gto - MPI @ms (Master)],
      vstroke: .5pt + luma(200),
      {
        import algorithmic: *
        let Init = Call.with("init")
        let UpdateSvb = Call.with("update_silverback")
        let DelegateComputation = Call.with("delegate_computation")
        let GatherResults = Call.with("gather_results")
        let Length = Call.with("length")
        Function(
          "GTO_MPI_Master",
          ($X$, $N$, $L B$, $U B$),
          {
            Init("")
            GrayedLineComment(
              Assign[$"Subpop"$][$X \/ N$],
              "Individuals per slave",
            )
            LineBreak
            GrayedLineComment(
              For(
                $t <- 1 "to" T$,
                {
                  DelegateComputation([$X["Subpop"]$])
                  Assign(
                    $"X[Subpop]","PopFit"$,
                    GatherResults([]),
                  )
                  Assign(
                    $"GlobalSilverback"$,
                    UpdateSvb([$X$]),
                  )
                },
              ),
              "Main evolution loop",
            )
            Assign[$"SilverbackFit"$][$"PopFit"["GlobalSilverback"]$]
            Return([$"GlobalSilverback"$, $"SilverbackFit"$])
          },
        )
      },
    ) <alg:ms-master>
  ],
)

#formatted-algo([#algorithm-figure(
  [@gto - MPI @ms (Slave)],
  vstroke: .5pt + luma(200),
  {
    import algorithmic: *
    let Init = Call.with("init")
    let RecvIndividuals = Call.with("recv_individuals")
    let Exploration = Call.with("exploration")
    let Exploitation = Call.with("exploitation")
    let SendResults = Call.with("send_results")
    let ObjFun = Call.with("objective_function")
    let GroupFormation = Call.with("group_formation")
    Function(
      "GTO_MPI_Slave",
      ($L B$, $U B$),
      {
        Init("")
        LineBreak
        GrayedLineComment(
          For(
            $t <- 1 "to" T$,
            {
              Assign[$C$][@eq:explr-c]
              Assign[$L$][@eq:explr-l]
              Assign($X$, RecvIndividuals([]))
              LineBreak
              Exploration([$X$, $L B$, $U B$])
              Assign(
                $"Silverback","PopFit"$,
                ObjFun([$X$]),
              )
              GroupFormation([$X$, $"PopFit"$, $"Silverback"$, $L B$, $U B$])
              LineBreak
              Exploitation([$X$, $L B$, $U B$])
              Assign(
                $"Silverback","PopFit"$,
                ObjFun([$X$]),
              )
              GroupFormation([$X$, $"PopFit"$, $"Silverback"$, $L B$, $U B$])
              LineBreak
              SendResults([$X$, $"Silverback"$, $"PopFit"$])
            },
          ),
          "Main evolution loop",
        )
      },
    )
  },
) <alg:ms-slave>])

// why this has some limitations, appropriately motivating why some operations lend themselves to effective parallelization and others do not as well as why some data structures may or may not minimize the burden of communication and synchronization.
// === Cellular model

=== Alternative parallelization strategies
Two additional parallelization strategies proposed by Liang et al. @Liang2022MultiGroupGTO were considered but ultimately not implemented: the @mgm and the @mgc.

The former divides the population into multiple independent groups, equivalently to the @im, but instead of exchanging individuals, it merges groups into larger ones at predetermined intervals. The choice of not implementing this model was dictated by two main considerations: merging groups with large populations would require significant communication overhead; moreover, once the groups are merged half of the computing resources would become idle while the remaining half performs the evolution on the larger group. The assumption is that these drawbacks might impact negatively on the scalability of the algorithm.

Conversely, the @mgc maintains multiple groups that evolve independently but periodically communicate to identify the best overall silverback; this individual is then broadcasted to all groups to guide their evolution. The communication overhead of this model is lower than that of the @ms and @mgm and likely comparable to that of the @im. However, the decision to not implement this model was based on the observation that its communication pattern is similar to that of the @im, as both involve infrequent exchanges of limited data. Given that the @im is more established in the literature, it was chosen over the @mgc.

=== Hybrid parallelization
As previously mentioned, both the @im and @ms models have been implemented using both exclusively @mpi and a combination of @mpi and @omp.

@sec:explr-loop-data-deps and @sec:ms-model-data-deps below discuss the data dependencies present in two selected code segments of the hybrid implementations.
For the sake of clarity and brevity, these sections are presented through pseudo-code snippets, that anyway accurately and closely reflect the actual code structure.
Further details on the hybrid implementations are provided in @sec:implementation.

==== Exploration loop data dependencies <sec:explr-loop-data-deps>
The exploration phase loop dependencies have been chosen as a significant example to illustrate the data dependencies that arise in parallel regions. These are present both in the @im and @ms hybrid implementations; the related pseudo-code
it is presented in @alg:exploration-data-deps. Note that this simply depicts a more detailed version of the exploration phase algorithm previously illustrated in @alg:explr-phase.

@tbl:explr-loop-data-deps summarizes data dependencies that were identified.

The major issue arises from the shared use of the $G X$ variable; in the third for loop (lines 15-20), $G X[i, j]$ might be subject to a non-loop carried anti-dependency if the randomly selected gorilla is exactly the $i$-th one, which is being updated in the current iteration.

Although each iteration writes to a distinct segment of this array, line 17 selects a random gorilla from the entire population, which may or may not have been updated yet by another iteration running in parallel. This situation can potentially create both flow and anti dependencies, depending on the randomly selected index.

One option to parallelize this section involves creating a temporary copy of the gorillas' positions before entering the loop, allowing each thread to read from this copy while updating the original positions. While this approach could enable parallelization and improve the overall performance, it would also alter the algorithm's behavior, as all gorillas would base their updates on the previous iteration's position rather than the most recent ones. Even though this modification might not significantly impact the optimization results, it would alter the algorithm's intended behavior.

#formatted-algo(
  [
    #algorithm-figure(
      [@gto - @im Exploration phase (detailed version)],
      vstroke: .5pt + luma(200),
      {
        import algorithmic: *
        let Init = Call.with("init")
        Function(
          "GTO_Island_Exploration",
          ($X$, $G X$, $L B$, $U B$),
          {
            GrayedLineComment(
              For(
                $i <- 1 "to" N$,
                {
                  IfElseChain(
                    $U(0, 1) < p$,
                    For(
                      $j <- 1 "to" "len"(G X[i])$,
                      {
                        Assign[$G X[i,j]$][$U(L B, U B)$]
                      },
                    ),
                    {
                      IfElseChain(
                        $U(0, 1) >= 0.5$,
                        For(
                          $j <- 1 "to" "len"(G X[i])$,
                          {
                            Assign[$H j$][$U(-C, C) * X[i,j]$]
                            Assign[$c$][$U(-C, 1 - C)$]
                            Assign[$G X[i,j]$][$c * X[i,j] + L times H j$]
                          },
                        ),
                        For(
                          $j <- 1 "to" "len"(G X[i])$,
                          {
                            GrayedComment[Difference between the current position and a random gorilla]
                            Assign[$"diff"$][$X[i, j] - G X[U(1, N), j]$]
                            Assign[$"term"$][$L * "diff" + U(0, "diff")$]
                            Assign[$G X[i,j]$][$X[i,j] - L * "term"$]
                          },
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
    ) <alg:exploration-data-deps>
  ],
)

#let explr-loop-data-deps = (
  (
    "var": [$"G X"[i, j]$],
    "early": (lines: "5, 12 or 19", it: "r", rw: "W"),
    "late": (lines: "17", it: [$i$ with $i > r$], rw: "R"),
    "carr": true,
  ),
  (
    "var": [$"G X"[i, j]$],
    "early": (lines: "17", it: $i$, rw: "R"),
    "late": (lines: "5, 12 or 19", it: [$r$ with $r > i$], rw: "W"),
    "carr": true,
  ),
  (
    "var": [$"G X"[i, j]$],
    "early": (lines: "17", it: $j$, rw: "R"),
    "late": (lines: "19", it: $j$, rw: "W"),
    "carr": false,
  ),
)
#data-deps-table(
  explr-loop-data-deps,
  [Data dependencies in the exploration phase loop. $r$ denotes a random index different from $i$.],
  "tbl:explr-loop-data-deps",
)


==== Master-slave specific data dependency <sec:ms-model-data-deps>
Another noteworthy data dependency arises in the @ms implementation when the master process splits the population into subpopulations to send to each slave process. This operation is performed within a loop, as illustrated in @alg:ms-pack-subpops. The overall idea is to copy the positions and fitness values of gorillas assigned to each slave into a contiguous buffer, which is then sent to the respective slave process; further implementation details are provided in @sec:implementation-ms.

@tbl:ms-pack-subpops-deps summarizes the identified data dependencies within the loop. For the sake of brevity, given that multiple lines have similar dependencies they have been grouped together in the same table entry.

Note that while $"BufferIdx"$ introduces dependencies, memory locations within the $"Buffer"$ array itself do not, as each iteration writes to a distinct segment of this array. Each usage of $"BufferIdx"$ has been highlighted in blue for easier reading. Other variables such as $X$, $"PopFit"$, $"Silverback"$ and $"SilverbackFit"$ are only read within the loop, thus they do not lead to any dependency.

In order to solve the data dependency while still enabling parallelization of the subpopulation packing process, the chosen approach involves _loop fissioning_. Specifically, for each slave process a serial loop is first executed to compute:
- The starting index of the subpopulation within the global population;
- The offset within the buffer where the subpopulation data should be written.

With these pre-computed values, the subsequent packing of subpopulations into the buffer can be performed in parallel, as each iteration operates on fully independent indexes and offsets.

#import algorithmic: arraify
#let IncrementAssign(var, val) = (var + $space$ + "+=" + $space$ + arraify(val).join(", "),)


#let ms-pack-subpops-deps = (
  (
    "var": [$"BufferIdx"$],
    "early": (lines: "19, 23, 27, 31", it: $i$, rw: "R"),
    "late": (lines: "20, 24, 28, 32", it: $i$, rw: "W"),
    "carr": false,
  ),
  (
    "var": [$"BufferIdx"$],
    "early": (lines: "20, 24, 28, 32", it: $i$, rw: "W"),
    "late": (lines: "19, 23, 27, 31", it: $i + 1$, rw: "R"),
    "carr": true,
  ),
  (
    "var": [$"BufferIdx"$],
    "early": (lines: "20, 24, 28, 32", it: $i$, rw: "W"),
    "late": (lines: "20, 24, 28, 32", it: $i + 1$, rw: "W"),
    "carr": true,
  ),
  (
    "var": [$"BufferIdx"$],
    "early": (lines: "19, 23, 27, 31", it: $i$, rw: "R"),
    "late": (lines: "20, 24, 28, 32", it: $i + 1$, rw: "W"),
    "carr": true,
  ),
)

#{
  show figure: set block(breakable: true)
  data-deps-table(
    ms-pack-subpops-deps,
    [Data dependencies in the subpopulation packing loop for the master process.],
    "tbl:ms-pack-subpops-deps",
  )
}

#formatted-algo(
  [
    #algorithm-figure(
      [@gto - @ms Pack subpopulations for sending],
      vstroke: .5pt + luma(200),
      {
        import algorithmic: *
        let ComputeSubPopSize = Call.with("subpop_size")
        let BufferSize = Call.with("buffer_size")
        let Allocate = Call.with("allocate")
        let BufferIdx = text($"BufferIdx"$, blue)
        Function(
          [GTO_Master_Pack #linebreak()],
          (
            $X$,
            $"PopFit"$,
            $"Silverback"$,
            $"SilverbackFit"$,
          ),
          {
            Assign[$"VarNo"$][$"len"(X[0])$]
            Assign[$"PopSize"$][$"len"(X)$]
            Assign[#BufferIdx][0]
            Assign($"Buffer"$, Allocate([]))
            LineBreak
            GrayedComment[Compute portion of $X$ and $"PopFit"$ for $"r"$]
            Assign($"StartIdxes"$, Allocate([]))
            For(
              $"r" <- 0 "to" "Rank" - 1$,
              {
                Assign(
                  $"CurrSize"$,
                  ComputeSubPopSize[$"PopSize"$, $"r"$, $"MpiSize"$],
                )
                Assign(
                  $"StartIdxes"[r]$,
                  $"StartIdxes"[r-1] + "CurrSize"$,
                )
              },
            )
            LineBreak
            For(
              $"r" <- 1 "to" "MpiSize" - 1$,
              {
                Assign(
                  $"SubpopSize"$,
                  ComputeSubPopSize[$"PopSize"$, $"r"$, $"MpiSize"$],
                )
                Assign(
                  $"StartIdx"$,
                  $"StartIdxes"[r]$,
                )
                LineBreak
                GrayedComment[Copy gorilla positions for $"r"$]
                Line(
                  $"Buffer"[\
                    quad #BufferIdx : \ quad #BufferIdx + "SubpopSize" * "VarNo" - 1
                    \
                  ] <-
                  X[\
                    quad "StartIdx" * "VarNo" : \ quad ("StartIdx" + "SubpopSize") * "VarNo" - 1\
                  ]$,
                )
                IncrementAssign(
                  BufferIdx,
                  $"SubpopSize" * "VarNo"$,
                )
                LineBreak
                GrayedComment[Copy gorilla fitness for $"r"$]
                Line(
                  $"Buffer"[\
                    quad #BufferIdx : \ quad #BufferIdx + "SubpopSize" - 1\
                  ] <-
                  "PopFit"["StartIdx" : "StartIdx" + "SubpopSize" - 1]$,
                )
                IncrementAssign(BufferIdx, $"SubpopSize"$)
                LineBreak
                Comment[Copy silverback score]
                Assign(
                  $"Buffer"[#BufferIdx]$,
                  $"SilverbackFit"$,
                )
                IncrementAssign(BufferIdx, $1$)
                LineBreak
                GrayedComment[Copy silverback position]
                Line(
                  $"Buffer"[\
                    quad #BufferIdx : \ quad #BufferIdx + "VarNo" - 1\
                  ] <-
                  "Silverback"[0 : "VarNo" - 1]$,
                )
                IncrementAssign(BufferIdx, $"VarNo"$)
              },
            )
            Return([$"Buffer"$])
          },
        )
      },
    ) <alg:ms-pack-subpops>
  ],
)
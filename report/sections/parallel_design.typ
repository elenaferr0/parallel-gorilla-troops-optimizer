#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs

#import "@preview/algorithmic:1.0.7"
#import algorithmic: algorithm-figure, style-algorithm
#show: style-algorithm

#show: init-glossary.with(defs)

= Parallel design
This section discusses the parallelization strategies adopted to implement the @gto algorithm. After a preliminary analysis of the opportunities for parallelism inherent in the sequential algorithm, two main parallelization models have been identified: the master-slave model and the island model. Both models have been implemented using @mpi for inter-process communication; moreover, hybrid implementations combining @mpi with @omp for intra-process parallelism have also been developed.

== Preliminary analysis
The @gto is a population-based algorithm, implying that a set of solutions is collectively mutated and evolved over several iterations. The main loop is inherently sequential, as each generation strictly depends on the previous one's results; however, the evolution of individuals within a single iteration is largely independent, with the exception of comparisons required to identify the silverback and the movement towards other gorillas in the exploration phase, as described in @eq:explr-move-to-others. This characteristic makes the algorithm well-suited for parallelization, as different individuals can be evaluated and updated concurrently without significant interdependencies.

It is also worth noting that the population can be split into different independent @subpop:pl, each maintaining its own silverback; once the entire evolution is terminated, the overall best can be identified by comparing silverbacks from all @subpop:pl.

Furthermore, the computation of the fitness function that evaluates the quality of each individual is also fully-parallelizable, as it does not depend on other individuals' scores.

== Parallelization strategies
In the literature, population-based algorithms are frequently parallelized through two main patterns: the @im and the @ms @DubreuilMasterSlave @Shinde2011ParallelizingMOGA.

// hybrid approaches between the two exist

=== @im
The @im is also referred to as a _coarse-grained_ parallelization approach; it runs independent @ea:pl on different computing nodes, each utilizing a distinct @subpop dubbed _island_ @Cao2020ParallelGA. These processors regularly cooperate by exchanging one or more selected individuals, the so-called migrants, according to a pre-determined topology. This technique is inspired by the natural evolution of species in isolated environments, where occasional migration introduces genetic diversity. Such diversity is beneficial for optimization, as it helps prevent premature convergence to suboptimal solutions and promotes exploration of the solution space.

In the context of the @im, the migration policy defines a set of rules governing the selection, transmission, and integration of migrants between islands.

In this work two different topologies have been implemented: the uni-directional ring and the hypercube, illustrated in @fig:ring and @fig:hypercube, respectively. In the former each island receives migrants from the preceding one and sends migrants to the subsequent one, in a clock-wise manner. In the latter each node sends and receives migrants from nodes whose binary representation differs by exactly one bit. For instance, in a system with 8 islands (3-bit binary representation), island 0 (000) exchanges migrants with islands 1 (001), 2 (010), and 4 (100).

#grid(
  align: bottom,
  columns: (1fr, 1fr),
  inset: 0.5em,
  [
    #figure(image("../imgs/ring.png", width: 80%), caption: "Uni-directional ring topology with 6 islands.")
    #label("fig:ring")
  ],
  [
    #figure(image("../imgs/hypercube.png"), caption: "Hypercube topology with 8 islands.")
    #label("fig:hypercube")
  ],
)

Clearly, the hypercube topology requires the number of islands to be a power of 2 and its communication overhead is higher than that of the ring topology; therefore, it is expected that the ring topology will perform better in terms of execution time. The rationale behind the choice of these two topologies lies in their contrasting characteristics: the ring topology is simple and has low communication overhead; conversely, the hypercube pattern is more complex but might allow for a faster dissemination of genetic material across islands due to its higher connectivity. Thus, in a real-world optimization scenario where the speed of convergence and quality of solutions is critical, the hypercube topology could potentially yield better results despite its increased communication costs.

For what concerns the migration policy, a synchronous approach has been adopted, where all islands pause their evolution at predetermined intervals to exchange migrants. At each migration event, the local silverback is selected and sent to the neighboring island according to the chosen topology. Upon receiving a migrant, each island evaluates its fitness and integrates it into its local population by replacing the worst-performing individual if the migrant exhibits superior fitness.

@alg:mpi-island illustrates the pseudo-code of the @gto algorithm implemented using the @im model with @mpi for inter-process communication. Each process manages its own population and silverback, performing exploration and exploitation independently. Every $M$ iterations, processes exchange their silverbacks.

#algorithm-figure(
  "Gorilla Troops Optimizer - MPI Island Model",
  vstroke: .5pt + luma(200),
  {
    import algorithmic: *
    let Init = Call.with("init")
    let ComputeSvb = Call.with("compute_silverback")
    let Exploration = Call.with("exploration")
    let Exploitation = Call.with("exploitation")
    let TransferMigrants = Call.with("transfer_migrants")
    let IntegrateMigrants = Call.with("integrate_migrants")
    Function(
      "GTO_MPI_Island",
      ($X$, $G X$, $L B$, $U B$, $M$),
      {
        Init("")
        Assign(
          $"Silverback", "Score"$,
          ComputeSvb([$X$]),
        )
        LineComment(
          For(
            $t <- 1 "to" T$,
            {
              Exploration([$X$, $L B$, $U B$])
              Assign(
                $"Silverback", "Score"$,
                ComputeSvb([$X$]),
              )
              LineBreak
              Exploitation([$X$, $L B$, $U B$])
              Assign(
                $"Silverback", "Score"$,
                ComputeSvb([$X$]),
              )
              LineBreak
              If($t "mod" M == 0$, {
                TransferMigrants([$X$, $G X$])
                IntegrateMigrants([$X$, $G X$])
              })
            },
          ),
          "Main evolution loop",
        )
        Return([$"Silverback"$, $"Score"$])
      },
    )
  },
) <alg:mpi-island>

The @im model is regarded as highly scalable given that communication is infrequent and limited in size, making it suitable to be executed on large-scale distributed systems.


// ### Master-Slave Model (M-S)

// *   The Master-Slave model is characterized by a **single population** managed by one processor, designated as the Master.
// *   The Master processor performs the core evolutionary operators, such as **selection, crossover, and mutation**.
// *   **Slave processors** are primarily utilized to efficiently distribute the computational load of the **time-consuming fitness evaluation task**.
// *   This approach is essentially a **simple transposition of the single processor algorithm** onto multiple processor architectures, enabling the reproducibility of results.
// *   The strategy typically results in **linear speed-up** when the computation of the objective function value for a given solution requires a relatively large amount of effort.
// *   The centralization of the population in the Master facilitates **easier data collection and analysis**.
// *   The model can handle nodes being dynamically added or removed without permanent loss of information, offering fault tolerance, making it suitable for **networks where computer availability may be limited**.
// *   A key limitation is that the Master node can become an **architectural bottleneck** if the population size is very high or if communication overheads are substantial, which may restrict scalability.
// *   The **Jakobovic Master-Slave** model is a variant where the master triggers the slaves, and each processor (including the master) runs the entire evaluation process independently using an initialized random population, which minimizes communication overhead.



// mention why the merge approach was not implemented
=== Master-slave model
// why this has some limitations, appropriately motivating why some operations lend themselves to effective parallelization and others do not as well as why some data structures may or may not minimize the burden of communication and synchronization.
// === Cellular model

=== Hybrid parallelization
==== Master-slave model
// data dependencies must be discussed
==== Island model
// data dependencies must be discussed

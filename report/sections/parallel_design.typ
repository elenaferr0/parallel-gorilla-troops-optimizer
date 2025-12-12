#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs

#show: init-glossary.with(defs)

= Parallel design 
// Preliminary study about the opportunities for parallelism inherent in the problem sequential algorithm.
This section discusses the parallelization strategies adopted to implement the @gto algorithm. After a preliminary analysis of the opportunities for parallelism inherent in the sequential algorithm, two main parallelization models have been identified: the master-slave model and the island model. Both models have been implemented using @mpi for inter-process communication; moreover, hybrid implementations combining @mpi with @omp for intra-process parallelism have also been developed.

== Preliminary analysis
The @gto is a population-based algorithm, implying that a set of solutions is collectively mutated and evolved over several iterations. The main loop is inherently sequential, as each generation strictly depends on the previous one's results; however, the evolution of individuals within a single iteration is largely independent, with the exception of comparisons required to identify the silverback and the movement towards other gorillas in the exploration phase, as described in @eq:explr-move-to-others. This characteristic makes the algorithm well-suited for parallelization, as different individuals can be evaluated and updated concurrently without significant interdependencies.

It is also worth noting that the population can be split into different independent @subpop:pl, each maintaining its own silverback; once the entire evolution is terminated, the overall best can be identified by comparing silverbacks from all @subpop:pl.

Furthermore, the computation of the fitness function that evaluates the quality of each individual is also fully-parallelizable, as it does not depend on other individuals' scores.

== Parallelization strategies
// state of the art analysis... cite some papers
In the literature, population-based algorithms are frequently parallelized through two main patterns: the @im and the @ms @DubreuilMasterSlave @Shinde2011ParallelizingMOGA.

// hybrid approaches between the two exist

=== @im
The @im is referred to as a _coarse-grained_ parallelization approach that runs independent @ea:pl on different computing nodes, dubbed _islands_, each utilizing a distinct @subpop @Cao2020ParallelGA. These processors regularly cooperate by exchanging one or more selected individuals, the so-called migrants, according to a pre-determined topology.

// say why this is beneficial for optimization
// Describe the adopted migration policy
// Include graphs of the topology, talk about pros and cons of different topologies
//  The fundamental idea is that restricting recombination within subpopulations (demes) improves the overall algorithmic performance, notably by **enhancing the balance between exploitation and exploration** of the solution space. 
// The model scales very well, as communication between nodes is typically **infrequent and limited**, making it highly suitable for computer clusters.
// say pros and cons 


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
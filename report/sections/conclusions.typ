#import "@preview/glossy:0.9.0": *
#import "../glossary.typ": defs
#show: init-glossary.with(defs)

= Conclusions
This work presented a comparison between two parallelization models, namely the @im and the @ms, applied to the @gto algorithm. The results from the @im model are overall satisfactory, demonstrating good scalability and performance improvements over the sequential implementation; however, some limitations in weak scalability were observed for larger problem sizes.

In contrast, the @ms model yielded suboptimal results, as expected due to its inherent communication overhead. While this work demonstrates the superiority of the @im over the @ms model, it is important to note that the performance of the @ms approach could be significantly enhanced when applied to problems with more computationally intensive fitness functions. In such scenarios, the overhead associated with communication and coordination between master and slave processes may be offset by the reduced time spent on fitness evaluations, potentially making the @ms model more competitive.

Finally, future work could focus on optimizing the @im implementation to address its weak scalability limitations; moreover, the implemented models could be tested on a wider range of benchmark functions and real-world problems to further validate their effectiveness and generalizability.
# Parallel Implementations of the Artificial Gorilla Troops Optimizer (GTO)

## 1. Island Model (MPI)
This model is focused on improving solution quality by maintaining diversity through independent search and periodic, controlled migration.

| Component | GTO Role | Implementation Steps | Migration Policy |
| :--- | :--- | :--- | :--- |
| **Island (Processor $i$)** | **Independent GTO Troop** | 1. Creates an independent sub-population ($N_{local}$). 2. Runs **full sequential GTO** for $R$ iterations. 3. Maintains its own **Local Silverback**. | **Frequency:** Typically every $R$ iterations (epoch). |
| **Communication Layer** | **Migration Coordination** | **Emigration:** Selects a migrant(s) (e.g., the $\mathbf{Local \ Silverback}$) and sends a **copy** to destination island(s). | **Selection (Emigration):** Choose the $\mathbf{Local \ Silverback}$ (Exploitation focus) OR Random/Diverse individuals (Exploration focus). |
| **Synchronization** | **Information Exchange** | **Immigration:** Receives migrant(s) from neighbors and integrates them into the local troop's population. | **Topology:** Ring, Star, or Fully Connected (defines who receives from whom). |
| **Population Update** | **Diversity Injection** | None (Migration is separate from GTO updates). | **Integration (Immigration):** $\mathbf{Replace \ Worst}$ (Exploitation focus) OR $\mathbf{Replace \ Random}$ (Exploration focus). |


---

## 2. Master-Slave (MPI)
This is the fastest model for convergence, focusing on distributing computation (updates and fitness) across slaves while centralizing the population and $\mathbf{X_{Silverback}}$ management on the Master.

| Phase | Master Rank (0) Action | Slave Ranks (1 to P-1) Action | Communication Type & Timing |
| :--- | :--- | :--- | :--- |
| **Pre-Loop** | Initializes total population ($N$), evaluates fitness, identifies **Global Silverback** ($\mathbf{X_{Silverback}}$). | None | Initialization |
| **Loop Start** | **1. Distribution (Scatter):** Sends subset of gorilla positions ($X_{subset}$) and current $\mathbf{X_{Silverback}}$ to all slaves. | **2. Receive:** Gets $X_{subset}$ and $\mathbf{X_{Silverback}}$. | **Master $\to$ Slaves (Every Iteration)** |
| **Slave Computation** | **3. Wait/Synchronize.** | **4. Compute Full GTO Logic:** Executes both **Exploration** and **Exploitation** phases using the received $\mathbf{X_{Silverback}}$ for guidance. Performs Boundary Checks and all Fitness Evaluations. | Local Computation |
| **Return Results** | **5. Wait/Receive (Gather):** Blocks until all slaves send back their final $GX_{final}$ positions and fitnesses. | **6. Send:** Returns the final $GX_{final}$ positions and fitnesses to the Master. | **Slaves $\to$ Master (Every Iteration)** |
| **Post-Loop** | **7. Update Global Silverback:** Aggregates all $GX_{final}$ results, updates $\mathbf{X_{Silverback}}$, and prepares for the next scatter. | Loops back to Step 1 (Receive). | Centralized Update |

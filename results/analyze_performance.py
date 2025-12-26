#!/usr/bin/env python3
import os
import re
import json
import csv
from pathlib import Path
from typing import Dict, List, Tuple
import matplotlib.pyplot as plt
import numpy as np

# Project root directory
PROJECT_ROOT = Path(__file__).parent.parent
RESULTS_DIR = Path(__file__).parent
OUTPUT_DIR = RESULTS_DIR / "output"
OUTPUT_DIR.mkdir(exist_ok=True)

# Create subdirectories for plots and data
PLOTS_DIR = OUTPUT_DIR / "plots"
DATA_DIR = OUTPUT_DIR / "data"
PLOTS_DIR.mkdir(exist_ok=True)
DATA_DIR.mkdir(exist_ok=True)

# Define project configurations
PROJECTS = {
    "serial": {
        "path": PROJECT_ROOT / "serial" / "output",
        "pattern": r"run_pop(\d+)",
        "log_file": "exec_timings.log",
        "is_parallel": False,
        "cpu_counts": [1]
    },
    "mpi_island": {
        "path": PROJECT_ROOT / "parallel" / "mpi_island" / "output",
        "pattern": r"run_pop(\d+)_cpus(\d+)_top(\d+)_place(pack|scatter)",
        "log_file": "exec_timings_rank_{}.log",
        "is_parallel": True,
        "has_topology": True,
        "has_placement": True,
        "name": "MPI Island Model",
        "cpu_counts": [1, 2, 4, 8, 16, 32, 64]
    },
    "mpi_master_slave": {
        "path": PROJECT_ROOT / "parallel" / "mpi_master_slave" / "output",
        "pattern": r"run_pop(\d+)_cpus(\d+)_place(pack|scatter)",
        "log_file": "exec_timings_rank_{}.log",
        "is_parallel": True,
        "has_topology": False,
        "has_placement": True,
        "name": "MPI Master-Slave",
        "cpu_counts": [2, 4, 8, 16, 32, 64]
    },
    "hybrid_island": {
        "path": PROJECT_ROOT / "parallel" / "hybrid_island" / "output",
        "pattern": r"run_pop(\d+)_cpus(\d+)_threads(\d+)_top(\d+)_place(pack|scatter)",
        "log_file": "exec_timings_rank_{}.log",
        "is_parallel": True,
        "has_topology": True,
        "has_threads": True,
        "has_placement": True,
        "name": "Hybrid Island Model",
        "cpu_counts": [1, 2, 4, 8, 16, 32, 64]
    },
    "hybrid_master_slave": {
        "path": PROJECT_ROOT / "parallel" / "hybrid_master_slave" / "output",
        "pattern": r"run_pop(\d+)_cpus(\d+)_threads(\d+)_place(pack|scatter)",
        "log_file": "exec_timings_rank_{}.log",
        "is_parallel": True,
        "has_topology": False,
        "has_threads": True,
        "has_placement": True,
        "name": "Hybrid Master-Slave",
        "cpu_counts": [2, 4, 8, 16, 32, 64]
    }
}

TOPOLOGY_NAMES = {0: "ring", 1: "hypercube"}
PROBLEM_SIZES = [256, 512, 1024]

# Define colors for placements and sizes (using matplotlib tab10 palette)
PLACEMENT_SIZE_COLORS = {
    ("pack", 256): "#1f77b4",  # blue
    ("pack", 512): "#aec7e8",  # light blue
    ("pack", 1024): "#2fcdde", # cyan
    ("scatter", 256): "#d62728", # red
    ("scatter", 512): "#f59e42", # orange
    ("scatter", 1024): "#f7c931" # yellow
}

# Define colors for weak scalability series (distinct colors)
WEAK_COLORS = {
    ('A', 'pack'): '#1f77b4',  # blue
    ('B', 'pack'): '#aec7e8',  # light blue
    ('C', 'pack'): '#2fcdde',  # cyan
    ('D', 'pack'): "#26c949",  # green

    ('A', 'scatter'): '#e377c2', # red
    ('B', 'scatter'): '#d62728', # light red
    ('C', 'scatter'): '#f59e42', # yellow
    ('D', 'scatter'): '#f7c931'  # pink
}


def parse_timing_file(filepath: Path) -> float:
    """Parse computation_time from a timing log file."""
    try:
        with open(filepath, 'r') as f:
            for line in f:
                if line.startswith("computation_time:"):
                    return float(line.split(":")[1].strip())
    except FileNotFoundError:
        return None
    return None


def get_parallel_avg_time(run_dir: Path, log_pattern: str, num_ranks: int, is_master_slave: bool = False) -> float:
    """Calculate average computation time across all ranks.

    For master-slave, only use rank 0 (master) timing as slaves may have invalid timings.
    """
    if is_master_slave:
        # Only use master (rank 0) timing
        log_file = run_dir / log_pattern.format(0)
        return parse_timing_file(log_file)

    times = []
    for rank in range(num_ranks):
        log_file = run_dir / log_pattern.format(rank)
        time = parse_timing_file(log_file)
        if time is not None:
            times.append(time)
    
    return sum(times) / len(times) if times else None


def collect_serial_times() -> Dict[int, float]:
    """Collect serial execution times for each problem size."""
    serial_times = {}
    config = PROJECTS["serial"]
    
    for run_dir in config["path"].iterdir():
        if not run_dir.is_dir():
            continue
        
        match = re.match(config["pattern"], run_dir.name)
        if match:
            pop_size = int(match.group(1))
            log_file = run_dir / config["log_file"]
            time = parse_timing_file(log_file)
            if time is not None:
                serial_times[pop_size] = time

    return serial_times


def collect_parallel_times(project_key: str) -> Dict:
    """Collect parallel execution times for a project."""
    config = PROJECTS[project_key]
    times = {}
    is_master_slave = "master_slave" in project_key

    for run_dir in config["path"].iterdir():
        if not run_dir.is_dir():
            continue
        
        match = re.match(config["pattern"], run_dir.name)
        if not match:
            continue
        
        groups = match.groups()
        pop_size = int(groups[0])
        cpus = int(groups[1])
        
        # Initialize nested dictionaries
        if pop_size not in times:
            times[pop_size] = {}
        if cpus not in times[pop_size]:
            times[pop_size][cpus] = {}

        if config.get("has_threads"):
            threads = int(groups[2])
            if threads not in times[pop_size][cpus]:
                times[pop_size][cpus][threads] = {}

            if config.get("has_topology"):
                topology = int(groups[3])
                placement = groups[4]
                if topology not in times[pop_size][cpus][threads]:
                    times[pop_size][cpus][threads][topology] = {}
            else:
                placement = groups[3]
        elif config.get("has_topology"):
            topology = int(groups[-2])  # topology is the second to last group
            placement = groups[-1]  # placement is the last group
            if topology not in times[pop_size][cpus]:
                times[pop_size][cpus][topology] = {}
        else:
            # No topology dimension
            placement = groups[-1]  # placement is the last group

        # Count rank files to determine the number of processes
        rank_files = list(run_dir.glob("exec_timings_rank_*.log"))
        num_ranks = len(rank_files)

        avg_time = get_parallel_avg_time(run_dir, config["log_file"], num_ranks, is_master_slave)
        if avg_time is not None:
            if config.get("has_threads"):
                if config.get("has_topology"):
                    times[pop_size][cpus][threads][topology][placement] = avg_time
                else:
                    times[pop_size][cpus][threads][placement] = avg_time
            elif config.get("has_topology"):
                times[pop_size][cpus][topology][placement] = avg_time
            else:
                times[pop_size][cpus][placement] = avg_time

    return times


def compute_speedup_efficiency(serial_times: Dict[int, float], 
                               parallel_times: Dict,
                               has_topology: bool, has_threads: bool) -> Tuple[Dict, Dict]:
    """Compute speedup and efficiency metrics."""
    speedup = {}
    efficiency = {}
    
    for pop_size in parallel_times:
        if pop_size not in serial_times:
            continue
        
        t_serial = serial_times[pop_size]
        speedup[pop_size] = {}
        efficiency[pop_size] = {}
        
        for cpus in parallel_times[pop_size]:
            if has_threads:
                speedup[pop_size][cpus] = {}
                efficiency[pop_size][cpus] = {}

                for threads in parallel_times[pop_size][cpus]:
                    if has_topology:
                        speedup[pop_size][cpus][threads] = {}
                        efficiency[pop_size][cpus][threads] = {}

                        for topology in parallel_times[pop_size][cpus][threads]:
                            speedup[pop_size][cpus][threads][topology] = {}
                            efficiency[pop_size][cpus][threads][topology] = {}

                            for placement in parallel_times[pop_size][cpus][threads][topology]:
                                t_parallel = parallel_times[pop_size][cpus][threads][topology][placement]
                                s_p = t_serial / t_parallel
                                e_p = s_p / cpus

                                speedup[pop_size][cpus][threads][topology][placement] = s_p
                                efficiency[pop_size][cpus][threads][topology][placement] = e_p
                    else:
                        speedup[pop_size][cpus][threads] = {}
                        efficiency[pop_size][cpus][threads] = {}

                        for placement in parallel_times[pop_size][cpus][threads]:
                            t_parallel = parallel_times[pop_size][cpus][threads][placement]
                            s_p = t_serial / t_parallel
                            e_p = s_p / cpus

                            speedup[pop_size][cpus][threads][placement] = s_p
                            efficiency[pop_size][cpus][threads][placement] = e_p
            elif has_topology:
                speedup[pop_size][cpus] = {}
                efficiency[pop_size][cpus] = {}
                
                for topology in parallel_times[pop_size][cpus]:
                    speedup[pop_size][cpus][topology] = {}
                    efficiency[pop_size][cpus][topology] = {}

                    for placement in parallel_times[pop_size][cpus][topology]:
                        t_parallel = parallel_times[pop_size][cpus][topology][placement]
                        s_p = t_serial / t_parallel
                        e_p = s_p / cpus

                        speedup[pop_size][cpus][topology][placement] = s_p
                        efficiency[pop_size][cpus][topology][placement] = e_p
            else:
                speedup[pop_size][cpus] = {}
                efficiency[pop_size][cpus] = {}

                for placement in parallel_times[pop_size][cpus]:
                    t_parallel = parallel_times[pop_size][cpus][placement]
                    s_p = t_serial / t_parallel
                    e_p = s_p / cpus

                    speedup[pop_size][cpus][placement] = s_p
                    efficiency[pop_size][cpus][placement] = e_p

    return speedup, efficiency


def format_timings_for_typst(parallel_times: Dict, has_topology: bool, has_threads: bool, cpu_counts: List[int]) -> Dict:
    """Format timing data in the structure used in the Typst file."""
    formatted = {}

    if has_topology:
        # Separate by topology
        for topology in [0, 1]:
            top_name = TOPOLOGY_NAMES[topology]
            formatted[top_name] = {}
            if has_threads:
                for pop_size in PROBLEM_SIZES:
                    if pop_size in parallel_times:
                        for cpus in parallel_times[pop_size]:
                            for threads in parallel_times[pop_size][cpus]:
                                if topology in parallel_times[pop_size][cpus][threads]:
                                    times = parallel_times[pop_size][cpus][threads][topology]
                                    key = f"{cpus},{threads}"
                                    if key not in formatted[top_name]:
                                        formatted[top_name][key] = {}
                                    formatted[top_name][key][str(pop_size)] = {k: round(v, 2) for k, v in times.items()}
            else:
                for cpus in cpu_counts:
                    formatted[top_name][str(cpus)] = {}
                    for pop_size in PROBLEM_SIZES:
                        formatted[top_name][str(cpus)][str(pop_size)] = {}
                        if pop_size in parallel_times and cpus in parallel_times[pop_size]:
                            if topology in parallel_times[pop_size][cpus]:
                                times = parallel_times[pop_size][cpus][topology]
                                formatted[top_name][str(cpus)][str(pop_size)] = {k: round(v, 2) for k, v in times.items()}
    else:
        # No topology dimension
        if has_threads:
            for pop_size in PROBLEM_SIZES:
                if pop_size in parallel_times:
                    for cpus in parallel_times[pop_size]:
                        for threads in parallel_times[pop_size][cpus]:
                            times = parallel_times[pop_size][cpus][threads]
                            key = f"{cpus},{threads}"
                            if key not in formatted:
                                formatted[key] = {}
                            formatted[key][str(pop_size)] = {k: round(v, 2) for k, v in times.items()}
        else:
            for cpus in cpu_counts:
                formatted[str(cpus)] = {}
                for pop_size in PROBLEM_SIZES:
                    formatted[str(cpus)][str(pop_size)] = {}
                    if pop_size in parallel_times and cpus in parallel_times[pop_size]:
                        times = parallel_times[pop_size][cpus]
                        formatted[str(cpus)][str(pop_size)] = {k: round(v, 2) for k, v in times.items()}

    return formatted


def plot_speedup(speedup: Dict, project_name: str, topology: int = None, cpu_counts: List[int] = None, project_key: str = None):
    """Plot speedup for different problem sizes."""
    if cpu_counts is None:
        cpu_counts = [1, 2, 4, 8, 16, 32, 64, 128]
    cpu_counts = [c for c in cpu_counts if c >= 2]
    plt.figure(figsize=(10, 6))

    for placement in ["pack", "scatter"]:
        for pop_size in PROBLEM_SIZES:
            if pop_size not in speedup:
                continue

            cpus_list = []
            speedup_list = []

            for cpus in sorted(speedup[pop_size].keys()):
                if cpus < 2:
                    continue
                if topology is not None:
                    if topology in speedup[pop_size][cpus] and placement in speedup[pop_size][cpus][topology]:
                        cpus_list.append(cpus)
                        speedup_list.append(speedup[pop_size][cpus][topology][placement])
                else:
                    if placement in speedup[pop_size][cpus]:
                        cpus_list.append(cpus)
                        speedup_list.append(speedup[pop_size][cpus][placement])

            if cpus_list:
                label = f'Size {pop_size} ({placement})'
                plt.plot(cpus_list, speedup_list, marker='o', label=label, color=PLACEMENT_SIZE_COLORS[(placement, pop_size)])

    # Add ideal speedup line
    if cpu_counts:
        min_cpus = min(cpu_counts)
        max_cpus = max(cpu_counts)
        plt.plot([min_cpus, max_cpus], [min_cpus, max_cpus], 'k--', label='Ideal', alpha=0.5)

    plt.xlabel('Number of CPUs')
    plt.ylabel('Speedup')
    plt.title(f'{project_name} - Speedup' +
              (f' ({TOPOLOGY_NAMES[topology].capitalize()})' if topology is not None else ''))
    plt.legend()
    plt.grid(True, alpha=0.3)
    # plt.xscale('log', base=2)  # Removed log scale for speedup

    # Set x-axis ticks to show actual CPU numbers
    ax = plt.gca()
    ax.set_xticks(cpu_counts)
    ax.set_xticklabels([str(c) for c in cpu_counts])

    # Save plot
    filename = f"{project_name.lower().replace(' ', '-')}-speedup"
    if topology is not None:
        filename += f"-{TOPOLOGY_NAMES[topology]}"
    
    # Create project-specific directory
    if project_key is not None:
        project_dir = PLOTS_DIR / project_key
    else:
        project_dir = PLOTS_DIR / project_name.lower().replace(' ', '_')
    project_dir.mkdir(exist_ok=True)

    plt.savefig(project_dir / f"{filename}.png", dpi=300, bbox_inches='tight')
    plt.close()
    
    return filename


def plot_efficiency(efficiency: Dict, project_name: str, topology: int = None, cpu_counts: List[int] = None, project_key: str = None):
    """Plot efficiency for different problem sizes."""
    if cpu_counts is None:
        cpu_counts = [1, 2, 4, 8, 16, 32, 64, 128]
    cpu_counts = [c for c in cpu_counts if c >= 2]
    plt.figure(figsize=(10, 6))
    
    for placement in ["pack", "scatter"]:
        for pop_size in PROBLEM_SIZES:
            if pop_size not in efficiency:
                continue

            cpus_list = []
            efficiency_list = []

            for cpus in sorted(efficiency[pop_size].keys()):
                if cpus < 2:
                    continue
                if topology is not None:
                    if topology in efficiency[pop_size][cpus] and placement in efficiency[pop_size][cpus][topology]:
                        cpus_list.append(cpus)
                        efficiency_list.append(efficiency[pop_size][cpus][topology][placement])
                else:
                    if placement in efficiency[pop_size][cpus]:
                        cpus_list.append(cpus)
                        efficiency_list.append(efficiency[pop_size][cpus][placement])

            if cpus_list:
                label = f'Size {pop_size} ({placement})'
                plt.plot(cpus_list, efficiency_list, marker='o', label=label, color=PLACEMENT_SIZE_COLORS[(placement, pop_size)])

    # Add ideal efficiency line (1.0)
    plt.axhline(y=1.0, color='k', linestyle='--', label='Ideal', alpha=0.5)

    plt.xlabel('Number of CPUs')
    plt.ylabel('Efficiency')
    plt.title(f'{project_name} - Efficiency' +
              (f' ({TOPOLOGY_NAMES[topology].capitalize()})' if topology is not None else ''))
    plt.legend()
    plt.grid(True, alpha=0.3)
    plt.xscale('log', base=2)
    
    # Set x-axis ticks to show actual CPU numbers
    ax = plt.gca()
    ax.set_xticks(cpu_counts)
    ax.set_xticklabels([str(c) for c in cpu_counts])

    # Save plot
    filename = f"{project_name.lower().replace(' ', '-')}-efficiency"
    if topology is not None:
        filename += f"-{TOPOLOGY_NAMES[topology]}"
    
    # Create project-specific directory
    if project_key is not None:
        project_dir = PLOTS_DIR / project_key
    else:
        project_dir = PLOTS_DIR / project_name.lower().replace(' ', '_')
    project_dir.mkdir(exist_ok=True)

    plt.savefig(project_dir / f"{filename}.png", dpi=300, bbox_inches='tight')
    plt.close()
    
    return filename


def plot_weak_scalability(efficiency: Dict, project_name: str, topology: int = None, project_key: str = None):
    """
    Plot weak scalability with series A, B, C, D.
    Each series scales CPUs and problem size proportionally.
    
    Series:
    - A: (2, 256) -> (4, 512) -> (8, 1024)
    - B: (4, 256) -> (8, 512) -> (16, 1024)
    - C: (8, 256) -> (16, 512) -> (32, 1024)
    - D: (16, 256) -> (32, 512) -> (64, 1024)
    """
    series_configs = {
        'A': [(2, 256), (4, 512), (8, 1024)],
        'B': [(4, 256), (8, 512), (16, 1024)],
        'C': [(8, 256), (16, 512), (32, 1024)],
        'D': [(16, 256), (32, 512), (64, 1024)]
    }
    
    plt.figure(figsize=(10, 6))
    
    for series_name, configs in series_configs.items():
        for placement in ["scatter", "pack"]:
            steps = []
            efficiency_values = []

            for i, (cpus, pop_size) in enumerate(configs, 1):
                if pop_size in efficiency and cpus in efficiency[pop_size]:
                    if topology is not None:
                        if topology in efficiency[pop_size][cpus] and placement in efficiency[pop_size][cpus][topology]:
                            steps.append(i)
                            efficiency_values.append(efficiency[pop_size][cpus][topology][placement])
                    else:
                        if placement in efficiency[pop_size][cpus]:
                            steps.append(i)
                            efficiency_values.append(efficiency[pop_size][cpus][placement])

            if steps:
                label = f'Series {series_name} ({placement})'
                plt.plot(steps, efficiency_values, marker='o', label=label, color=WEAK_COLORS[(series_name, placement)])

    plt.xlabel('Step')
    plt.ylabel('Efficiency')
    plt.title(f'{project_name} - Weak Scalability' +
              (f' ({TOPOLOGY_NAMES[topology].capitalize()})' if topology is not None else ''))
    plt.xticks([1, 2, 3], [1, 2, 3])
    plt.legend()
    plt.grid(True, alpha=0.3)
    
    # Save plot
    filename = f"{project_name.lower().replace(' ', '-')}-weak-scalability"
    if topology is not None:
        filename += f"-{TOPOLOGY_NAMES[topology]}"
    
    # Create project-specific directory
    if project_key is not None:
        project_dir = PLOTS_DIR / project_key
    else:
        project_dir = PLOTS_DIR / project_name.lower().replace(' ', '_')
    project_dir.mkdir(exist_ok=True)

    plt.savefig(project_dir / f"{filename}.png", dpi=300, bbox_inches='tight')
    plt.close()
    
    return filename


def analyze_project(project_key: str, serial_times: Dict[int, float]):
    """Analyze a parallel project and generate all outputs."""
    config = PROJECTS[project_key]
    project_name = config["name"]
    has_topology = config.get("has_topology", False)
    has_threads = config.get("has_threads", False)

    print(f"\n{'='*60}")
    print(f"Analyzing: {project_name}")
    print(f"{'='*60}")
    
    # Collect timing data
    print("Collecting timing data...")
    parallel_times = collect_parallel_times(project_key)
    
    # Overwrite 1 CPU timings with serial times
    for pop_size in parallel_times:
        if pop_size in serial_times and 1 in parallel_times[pop_size]:
            serial_time = serial_times[pop_size]
            def set_serial(d):
                if isinstance(d, dict):
                    for k, v in d.items():
                        if isinstance(v, dict):
                            set_serial(v)
                        else:
                            d[k] = serial_time
            set_serial(parallel_times[pop_size][1])

    # Format timings for Typst
    formatted_timings = format_timings_for_typst(parallel_times, has_topology, has_threads, config["cpu_counts"])

    # Create project-specific data directory
    project_data_dir = DATA_DIR / project_key
    project_data_dir.mkdir(exist_ok=True)

    # Save formatted timings
    timings_file = project_data_dir / f"{project_key}_timings.json"
    with open(timings_file, 'w') as f:
        json.dump(formatted_timings, f, indent=2)
    print(f"✓ Saved timings to {timings_file.relative_to(OUTPUT_DIR)}")

    # Compute speedup and efficiency
    print("Computing speedup and efficiency...")
    speedup, efficiency = compute_speedup_efficiency(serial_times, parallel_times, has_topology, has_threads)

    if has_topology:
        # Process each topology separately
        for topology in [0, 1]:
            top_name = TOPOLOGY_NAMES[topology]
            print(f"\nProcessing {top_name} topology...")
            
            # Extract data for this topology
            speedup_top = {}
            efficiency_top = {}
            
            for pop_size in speedup:
                speedup_top[pop_size] = {}
                efficiency_top[pop_size] = {}
                for cpus in speedup[pop_size]:
                    if has_threads:
                        speedup_top[pop_size][cpus] = {}
                        efficiency_top[pop_size][cpus] = {}
                        for threads in speedup[pop_size][cpus]:
                            if topology in speedup[pop_size][cpus][threads]:
                                speedup_top[pop_size][cpus][threads] = {topology: speedup[pop_size][cpus][threads][topology]}
                                efficiency_top[pop_size][cpus][threads] = {topology: efficiency[pop_size][cpus][threads][topology]}
                    else:
                        if topology in speedup[pop_size][cpus]:
                            speedup_top[pop_size][cpus] = {topology: speedup[pop_size][cpus][topology]}
                            efficiency_top[pop_size][cpus] = {topology: efficiency[pop_size][cpus][topology]}

            # Save JSON files
            speedup_file = project_data_dir / f"{project_key}_speedup_{top_name}.json"
            efficiency_file = project_data_dir / f"{project_key}_efficiency_{top_name}.json"

            with open(speedup_file, 'w') as f:
                json.dump(speedup_top, f, indent=2)
            with open(efficiency_file, 'w') as f:
                json.dump(efficiency_top, f, indent=2)
            
            print(f"  ✓ Saved {speedup_file.relative_to(OUTPUT_DIR)}")
            print(f"  ✓ Saved {efficiency_file.relative_to(OUTPUT_DIR)}")

            # Generate plots
            if "hybrid" not in project_key:
                plot_speedup(speedup_top, project_name, topology, config["cpu_counts"], project_key)
                plot_efficiency(efficiency_top, project_name, topology, config["cpu_counts"], project_key)
                plot_weak_scalability(efficiency_top, project_name, topology, project_key)

                print(f"  ✓ Generated all plots for {top_name} topology")
            else:
                # For hybrid, create version without threads, taking min over threads
                speedup_no_threads = {}
                efficiency_no_threads = {}
                for pop_size in speedup_top:
                    speedup_no_threads[pop_size] = {}
                    efficiency_no_threads[pop_size] = {}
                    for cpus in speedup_top[pop_size]:
                        speedup_no_threads[pop_size][cpus] = {}
                        efficiency_no_threads[pop_size][cpus] = {}
                        for threads in speedup_top[pop_size][cpus]:
                            if topology in speedup_top[pop_size][cpus][threads]:
                                for placement in speedup_top[pop_size][cpus][threads][topology]:
                                    s = speedup_top[pop_size][cpus][threads][topology][placement]
                                    e = efficiency_top[pop_size][cpus][threads][topology][placement]
                                    if placement not in speedup_no_threads[pop_size][cpus] or s > speedup_no_threads[pop_size][cpus][placement]:
                                        speedup_no_threads[pop_size][cpus][placement] = s
                                        efficiency_no_threads[pop_size][cpus][placement] = e

                plot_speedup(speedup_no_threads, project_name, cpu_counts=config["cpu_counts"], project_key=project_key)
                plot_efficiency(efficiency_no_threads, project_name, cpu_counts=config["cpu_counts"], project_key=project_key)
                plot_weak_scalability(efficiency_no_threads, project_name, project_key=project_key)

                print(f"✓ Generated all plots")
    else:
        # No topology dimension
        # Save JSON files
        speedup_file = project_data_dir / f"{project_key}_speedup.json"
        efficiency_file = project_data_dir / f"{project_key}_efficiency.json"

        with open(speedup_file, 'w') as f:
            json.dump(speedup, f, indent=2)
        with open(efficiency_file, 'w') as f:
            json.dump(efficiency, f, indent=2)
        
        print(f"✓ Saved {speedup_file.relative_to(OUTPUT_DIR)}")
        print(f"✓ Saved {efficiency_file.relative_to(OUTPUT_DIR)}")

        # Generate plots
        if "hybrid" not in project_key:
            plot_speedup(speedup, project_name, cpu_counts=config["cpu_counts"], project_key=project_key)
            plot_efficiency(efficiency, project_name, cpu_counts=config["cpu_counts"], project_key=project_key)
            plot_weak_scalability(efficiency, project_name, project_key=project_key)

            print(f"✓ Generated all plots")
        else:
            # For hybrid, create version without threads, taking max speedup over threads
            speedup_no_threads = {}
            efficiency_no_threads = {}
            for pop_size in speedup:
                speedup_no_threads[pop_size] = {}
                efficiency_no_threads[pop_size] = {}
                for cpus in speedup[pop_size]:
                    speedup_no_threads[pop_size][cpus] = {}
                    efficiency_no_threads[pop_size][cpus] = {}
                    for threads in speedup[pop_size][cpus]:
                        for placement in speedup[pop_size][cpus][threads]:
                            s = speedup[pop_size][cpus][threads][placement]
                            e = efficiency[pop_size][cpus][threads][placement]
                            if placement not in speedup_no_threads[pop_size][cpus] or s > speedup_no_threads[pop_size][cpus][placement]:
                                speedup_no_threads[pop_size][cpus][placement] = s
                                efficiency_no_threads[pop_size][cpus][placement] = e

            plot_speedup(speedup_no_threads, project_name, cpu_counts=config["cpu_counts"], project_key=project_key)
            plot_efficiency(efficiency_no_threads, project_name, cpu_counts=config["cpu_counts"], project_key=project_key)
            plot_weak_scalability(efficiency_no_threads, project_name, project_key=project_key)

            print(f"✓ Generated all plots")


def generate_comparison_json():
    """Generate JSON files comparing MPI and Hybrid timings for pack placement."""

    def extract_cpu_set_from_keys(keys):
        """Given iterable of keys like '4' or '4,2' return set of ints of cpu counts."""
        s = set()
        for k in keys:
            try:
                cpu_str = str(k).split(",")[0]
                s.add(int(cpu_str))
            except Exception:
                continue
        return s

    # Island comparison
    island_comparison = {}

    # Load timings
    mpi_island_file = DATA_DIR / "mpi_island" / "mpi_island_timings.json"
    hybrid_island_file = DATA_DIR / "hybrid_island" / "hybrid_island_timings.json"

    with open(mpi_island_file, 'r') as f:
        mpi_island = json.load(f)
    with open(hybrid_island_file, 'r') as f:
        hybrid_island = json.load(f)

    for top_name in ["ring", "hypercube"]:
        island_comparison[top_name] = {"MPI": {}, "Hybrid": {}}

        # Build sets of CPUs available in hybrid (keys like "cpus,threads")
        hybrid_keys = hybrid_island.get(top_name, {}).keys()
        hybrid_cpu_set = extract_cpu_set_from_keys(hybrid_keys)

        # MPI
        for key in mpi_island.get(top_name, {}):
            try:
                cpus = int(key)
            except Exception:
                continue
            # Only include MPI entries that have a corresponding cpu count in hybrid
            if cpus not in hybrid_cpu_set:
                continue
            island_comparison[top_name]["MPI"][str(cpus)] = {}
            for pop_size_str in mpi_island[top_name][key]:
                if "pack" in mpi_island[top_name][key][pop_size_str]:
                    time_mpi = mpi_island[top_name][key][pop_size_str]["pack"]
                    island_comparison[top_name]["MPI"][str(cpus)][pop_size_str] = round(time_mpi, 2)

        # Hybrid: only include hybrid entries whose cpu part is in mpi keys (intersection)
        mpi_cpu_set = set()
        for k in mpi_island.get(top_name, {}).keys():
            try:
                mpi_cpu_set.add(int(k))
            except Exception:
                continue
        hybrid_keys_all = hybrid_island.get(top_name, {}).keys()
        for key in hybrid_keys_all:
            cpu_part = str(key).split(",")[0]
            try:
                cpu_int = int(cpu_part)
            except Exception:
                continue
            if cpu_int not in mpi_cpu_set:
                # skip hybrid entries that don't have a matching MPI cpu count
                continue
            island_comparison[top_name]["Hybrid"][key] = {}
            for pop_size_str in hybrid_island[top_name][key]:
                if "pack" in hybrid_island[top_name][key][pop_size_str]:
                    time_hybrid = hybrid_island[top_name][key][pop_size_str]["pack"]
                    island_comparison[top_name]["Hybrid"][key][pop_size_str] = round(time_hybrid, 2)

        # Now generate JSON for this topology
        rows = []
        mpi_cpus = set(int(k) for k in island_comparison[top_name]["MPI"])
        hybrid_cpus = set(int(k.split(',')[0]) for k in island_comparison[top_name]["Hybrid"])
        all_cpus = sorted(mpi_cpus | hybrid_cpus)

        for cpus in all_cpus:
            row = {'cpus': cpus}
            for pop_size in ['256', '512', '1024']:
                # MPI
                if str(cpus) in island_comparison[top_name]["MPI"] and pop_size in island_comparison[top_name]["MPI"][str(cpus)]:
                    row[f'mpi_{pop_size}'] = island_comparison[top_name]["MPI"][str(cpus)][pop_size]
                else:
                    row[f'mpi_{pop_size}'] = None

                # Hybrid: min time for this cpus and pop_size
                min_time = float('inf')
                for key in island_comparison[top_name]["Hybrid"]:
                    if key.startswith(f'{cpus},') and pop_size in island_comparison[top_name]["Hybrid"][key]:
                        time_val = island_comparison[top_name]["Hybrid"][key][pop_size]
                        if time_val < min_time:
                            min_time = time_val
                if min_time != float('inf'):
                    row[f'hybrid_{pop_size}'] = min_time
                else:
                    row[f'hybrid_{pop_size}'] = None
            rows.append(row)

        # Write JSON
        filename = f'island_{top_name}_comparison.json'
        with open(DATA_DIR / filename, 'w') as f:
            json.dump(rows, f, indent=2)
        print(f"✓ Saved island {top_name} comparison to {DATA_DIR / filename}")

    # Master-Slave comparison
    master_slave_comparison = {"MPI": {}, "Hybrid": {}}

    mpi_master_slave_file = DATA_DIR / "mpi_master_slave" / "mpi_master_slave_timings.json"
    hybrid_master_slave_file = DATA_DIR / "hybrid_master_slave" / "hybrid_master_slave_timings.json"

    with open(mpi_master_slave_file, 'r') as f:
        mpi_master_slave = json.load(f)
    with open(hybrid_master_slave_file, 'r') as f:
        hybrid_master_slave = json.load(f)

    # Build hybrid cpu set (keys like "cpus,threads")
    hybrid_ms_cpu_set = extract_cpu_set_from_keys(hybrid_master_slave.keys())
    # Build mpi cpu set
    mpi_ms_cpu_set = set()
    for k in mpi_master_slave.keys():
        try:
            mpi_ms_cpu_set.add(int(k))
        except Exception:
            continue

    # MPI: only include cpus that exist in hybrid
    for key in mpi_master_slave:
        try:
            cpus = int(key)
        except Exception:
            continue
        if cpus not in hybrid_ms_cpu_set:
            continue
        master_slave_comparison["MPI"][str(cpus)] = {}
        for pop_size_str in mpi_master_slave[key]:
            if "pack" in mpi_master_slave[key][pop_size_str]:
                time_mpi = mpi_master_slave[key][pop_size_str]["pack"]
                master_slave_comparison["MPI"][str(cpus)][pop_size_str] = round(time_mpi, 2)

    # Hybrid: only include hybrid entries whose cpu part is in mpi set
    for key in hybrid_master_slave:
        cpu_part = str(key).split(",")[0]
        try:
            cpu_int = int(cpu_part)
        except Exception:
            continue
        if cpu_int not in mpi_ms_cpu_set:
            continue
        master_slave_comparison["Hybrid"][key] = {}
        for pop_size_str in hybrid_master_slave[key]:
            if "pack" in hybrid_master_slave[key][pop_size_str]:
                time_hybrid = hybrid_master_slave[key][pop_size_str]["pack"]
                master_slave_comparison["Hybrid"][key][pop_size_str] = round(time_hybrid, 2)

    # Now generate JSON for master-slave
    rows = []
    mpi_cpus = set(int(k) for k in master_slave_comparison["MPI"])
    hybrid_cpus = set(int(k.split(',')[0]) for k in master_slave_comparison["Hybrid"])
    all_cpus = sorted(mpi_cpus | hybrid_cpus)

    for cpus in all_cpus:
        row = {'cpus': cpus}
        for pop_size in ['256', '512', '1024']:
            # MPI
            if str(cpus) in master_slave_comparison["MPI"] and pop_size in master_slave_comparison["MPI"][str(cpus)]:
                row[f'mpi_{pop_size}'] = master_slave_comparison["MPI"][str(cpus)][pop_size]
            else:
                row[f'mpi_{pop_size}'] = None

            # Hybrid: min time for this cpus and pop_size
            min_time = float('inf')
            for key in master_slave_comparison["Hybrid"]:
                if key.startswith(f'{cpus},') and pop_size in master_slave_comparison["Hybrid"][key]:
                    time_val = master_slave_comparison["Hybrid"][key][pop_size]
                    if time_val < min_time:
                        min_time = time_val
            if min_time != float('inf'):
                row[f'hybrid_{pop_size}'] = min_time
            else:
                row[f'hybrid_{pop_size}'] = None
        rows.append(row)

    # Write JSON
    filename = 'master_slave_comparison.json'
    with open(DATA_DIR / filename, 'w') as f:
        json.dump(rows, f, indent=2)
    print(f"✓ Saved master-slave comparison to {DATA_DIR / filename}")


def main():
    """Main execution function."""
    print("HPC GTO Performance Analysis")
    print("="*60)
    
    # Collect serial times
    print("\nCollecting serial execution times...")
    serial_times = collect_serial_times()
    
    # Save serial times
    serial_file = DATA_DIR / "serial_timings.json"
    with open(serial_file, 'w') as f:
        json.dump(serial_times, f, indent=2)
    print(f"✓ Saved serial timings to {serial_file.relative_to(OUTPUT_DIR)}")
    print(f"  Serial times: {serial_times}")
    
    # Analyze each parallel project
    parallel_projects = ["mpi_island", "mpi_master_slave", "hybrid_island", "hybrid_master_slave"]
    
    for project_key in parallel_projects:
        try:
            analyze_project(project_key, serial_times)
        except Exception as e:
            print(f"\n✗ Error analyzing {project_key}: {e}")
            import traceback
            traceback.print_exc()
    
    # Generate comparison JSON
    print("\nGenerating comparison JSON...")
    generate_comparison_json()

    print("\n" + "="*60)
    print("Analysis complete!")
    print(f"All results saved to: {OUTPUT_DIR}")
    print("="*60)


if __name__ == "__main__":
    main()

import csv
import os
import re

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

plt.style.use('seaborn-v0_8' if 'seaborn-v0_8' in plt.style.available else 'default')

try:
    base_path = '/home/elena/Documents/projects/hpc_unitn'
    variants = ['serial', 'parallel/mpi_island', 'parallel/mpi_master_slave', 'parallel/hybrid_island',
                'parallel/hybrid_master_slave']

    data = []

    topology_names = {0: 'Ring', 1: 'Hypercube'}

    for variant in variants:
        output_dir = os.path.join(base_path, variant, 'output')
        if not os.path.exists(output_dir):
            continue
        for run_dir in os.listdir(output_dir):
            run_path = os.path.join(output_dir, run_dir)
            if not os.path.isdir(run_path):
                continue
            # parse name: run_pop{POP_SIZE}_cpus{CPUS}_threads{THREADS}_top{TOP}
            match = re.match(r'run_pop(\d+)(?:_cpus(\d+))?(?:_threads(\d+))?(?:_top(\d+))?', run_dir)
            if not match:
                continue
            pop_size = int(match.group(1))
            cpus = int(match.group(2)) if match.group(2) else 1  # serial has 1
            threads = int(match.group(3)) if match.group(3) else 1
            topology = int(match.group(4)) if match.group(4) else 0
            # find timing files
            if variant == 'serial':
                timing_file = os.path.join(run_path, 'exec_timings.log')
                if not os.path.exists(timing_file):
                    continue
                with open(timing_file, 'r') as f:
                    lines = f.readlines()
                    total_time = float(lines[0].split(': ')[1])
                avg_total_time = total_time
            elif variant in ['parallel/mpi_master_slave', 'parallel/hybrid_master_slave']:
                timing_file = os.path.join(run_path, 'exec_timings_rank_0.log')
                if not os.path.exists(timing_file):
                    continue
                with open(timing_file, 'r') as f:
                    lines = f.readlines()
                    total_time = float(lines[0].split(': ')[1])
                avg_total_time = total_time
            else:
                times = []
                for rank in range(cpus):
                    timing_file = os.path.join(run_path, f'exec_timings_rank_{rank}.log')
                    if not os.path.exists(timing_file):
                        continue
                    with open(timing_file, 'r') as f:
                        lines = f.readlines()
                        total_time = float(lines[0].split(': ')[1])
                        times.append(total_time)
                if not times:
                    continue
                avg_total_time = sum(times) / len(times)
            data.append({
                'variant': variant,
                'pop_size': pop_size,
                'cpus': cpus,
                'threads': threads,
                'topology': topology,
                'total_time': avg_total_time
            })

    # compute serial times
    serial_total = {}
    for d in data:
        if d['cpus'] == 1:
            if d['pop_size'] not in serial_total or d['total_time'] < serial_total[d['pop_size']]:
                serial_total[d['pop_size']] = d['total_time']

    # add speedup and efficiency
    for d in data:
        if d['variant'] != 'serial' and d['pop_size'] in serial_total:
            d['speedup'] = serial_total[d['pop_size']] / d['total_time']
            d['efficiency'] = d['speedup'] / d['cpus']

    # create directories for CSVs
    strong_dir = os.path.join(base_path, 'benchmark_results', 'reports', 'strong_scalability')
    os.makedirs(strong_dir, exist_ok=True)
    weak_dir = os.path.join(base_path, 'benchmark_results', 'reports', 'weak_scalability')
    os.makedirs(weak_dir, exist_ok=True)
    reports_dir = os.path.join(base_path, 'benchmark_results', 'reports')
    plots_dir = os.path.join(base_path, 'benchmark_results', 'plots')
    strong_plots_dir = os.path.join(plots_dir, 'strong_scalability')
    weak_plots_dir = os.path.join(plots_dir, 'weak_scalability')
    os.makedirs(strong_plots_dir, exist_ok=True)
    os.makedirs(weak_plots_dir, exist_ok=True)

    # export CSVs for strong scalability (fixed pop_size, varying cpus)
    for variant in variants:
        if variant == 'serial':
            continue
        variant_data = [d for d in data if d['variant'] == variant]
        pop_sizes = set(d['pop_size'] for d in variant_data)
        for pop in pop_sizes:
            topologies = set(d['topology'] for d in variant_data if d['pop_size'] == pop)
            for top in topologies:
                runs = [d for d in variant_data if d['pop_size'] == pop and d['topology'] == top and 'speedup' in d]
                if len(runs) < 2:
                    continue
                from collections import defaultdict
                cpu_groups = defaultdict(list)
                for r in runs:
                    cpu_groups[r['cpus']].append(r)
                csv_path = os.path.join(strong_dir, f'{variant.replace("/", "_")}_pop{pop}_top{top}_strong.csv')
                with open(csv_path, 'w', newline='') as f:
                    writer = csv.writer(f)
                    writer.writerow(['cpus', 'speedup', 'efficiency', 'total_time'])
                    for cpus in sorted(cpu_groups.keys()):
                        group = cpu_groups[cpus]
                        avg_time = sum(r['total_time'] for r in group) / len(group)
                        speedup = serial_total[pop] / avg_time
                        efficiency = speedup / cpus
                        writer.writerow([cpus, speedup, efficiency, avg_time])

    # export CSVs for weak scalability (assuming pop_size varies with cpus)
    for variant in variants:
        if variant == 'serial':
            continue
        variant_data = [d for d in data if d['variant'] == variant and 'speedup' in d]
        if not variant_data:
            continue
        topologies = set(d['topology'] for d in variant_data)
        pop_sizes = set(d['pop_size'] for d in variant_data)
        for top in topologies:
            for pop in pop_sizes:
                runs = [d for d in variant_data if d['topology'] == top and d['pop_size'] == pop]
                if not runs:
                    continue
                from collections import defaultdict
                cpu_groups = defaultdict(list)
                for r in runs:
                    cpu_groups[r['cpus']].append(r)
                csv_path = os.path.join(weak_dir, f'{variant.replace("/", "_")}_pop{pop}_top{top}_weak.csv')
                with open(csv_path, 'w', newline='') as f:
                    writer = csv.writer(f)
                    writer.writerow(['cpus', 'pop_size', 'total_time', 'speedup', 'efficiency'])
                    for cpus in sorted(cpu_groups.keys()):
                        group = cpu_groups[cpus]
                        avg_time = sum(r['total_time'] for r in group) / len(group)
                        speedup = serial_total[pop] / avg_time
                        efficiency = speedup / cpus
                        writer.writerow([cpus, pop, avg_time, speedup, efficiency])

    # generate report
    report = []
    report.append("Benchmark Report")
    for variant in variants:
        if variant == 'serial':
            report.append("\nSerial:")
            for d in data:
                if d['variant'] == 'serial':
                    report.append(f"  pop_size: {d['pop_size']}, total_time: {d['total_time']:.4f}")
        else:
            report.append(f"\n{variant}:")
            for d in data:
                if d['variant'] == variant:
                    s = f"  pop_size: {d['pop_size']}, cpus: {d['cpus']}, topology: {d['topology']}, total_time: {d['total_time']:.4f}"
                    if 'speedup' in d:
                        s += f", speedup: {d['speedup']:.4f}, efficiency: {d['efficiency']:.4f}"
                    report.append(s)

    with open(os.path.join(reports_dir, 'report.txt'), 'w') as f:
        f.write('\n'.join(report))

    # Plot combined strong scalability (different pop sizes, same topology)
    from collections import defaultdict

    strong_pop_groups = defaultdict(list)
    for csv_file in os.listdir(strong_dir):
        if not csv_file.endswith('.csv'):
            continue
        match = re.match(r'(.*)_pop(\d+)_top(\d+)_strong\.csv', csv_file)
        if match:
            variant = match.group(1).replace('_', '/')
            pop = match.group(2)
            top = match.group(3)
            key = (variant, top)
            strong_pop_groups[key].append((pop, csv_file))

    for (variant, top), pops in strong_pop_groups.items():
        if len(pops) < 2:
            continue
        fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 6))
        colors = plt.cm.viridis(np.linspace(0, 1, len(pops)))
        markers = ['o', 's', '^', 'D', 'v', 'p']
        for i, (pop, csv_file) in enumerate(sorted(pops, key=lambda x: int(x[0]))):
            csv_path = os.path.join(strong_dir, csv_file)
            df = pd.read_csv(csv_path)
            if df.empty:
                continue
            marker = markers[i % len(markers)]
            ax1.plot(df['cpus'], df['speedup'], marker=marker, color=colors[i], label=f'Pop {pop}', linewidth=2)
            ax2.plot(df['cpus'], df['efficiency'], marker=marker, color=colors[i], label=f'Pop {pop}', linewidth=2)
        ax1.plot(df['cpus'], df['cpus'], '--', color='grey', label='Ideal', linewidth=1.5)
        ax1.set_xlabel('CPUs', fontsize=12)
        ax1.set_ylabel('Speedup', fontsize=12)
        ax1.set_title(
            f'{variant.replace("parallel/", "").replace("_", " ").title()} - {topology_names[int(top)]} - Strong Speedup',
            fontsize=14)
        ax1.legend(fontsize=10)
        ax1.grid(True, alpha=0.3)
        ax2.axhline(y=1, linestyle='--', color='grey', label='Ideal', linewidth=1.5)
        ax2.set_xlabel('CPUs', fontsize=12)
        ax2.set_ylabel('Efficiency', fontsize=12)
        ax2.set_title(
            f'{variant.replace("parallel/", "").replace("_", " ").title()} - {topology_names[int(top)]} - Strong Efficiency',
            fontsize=14)
        ax2.legend(fontsize=10)
        ax2.grid(True, alpha=0.3)
        plt.tight_layout()
        plot_path = os.path.join(strong_plots_dir, f'{variant.replace("/", "_")}_top{top}_pop_combined_strong.png')
        plt.savefig(plot_path, dpi=600, bbox_inches='tight')
        plt.close()

        # Export combined CSV
        combined_csv_path = os.path.join(strong_dir, f'{variant.replace("/", "_")}_top{top}_pop_combined_strong.csv')
        with open(combined_csv_path, 'w', newline='') as f:
            writer = csv.writer(f)
            header = ['cpus']
            for pop, _ in sorted(pops, key=lambda x: int(x[0])):
                header.extend([f'speedup_pop{pop}', f'efficiency_pop{pop}'])
            writer.writerow(header)
            cpus_list = df['cpus'].tolist()
            for j, cpu in enumerate(cpus_list):
                row = [cpu]
                for pop, csv_file in sorted(pops, key=lambda x: int(x[0])):
                    csv_path_inner = os.path.join(strong_dir, csv_file)
                    df_inner = pd.read_csv(csv_path_inner)
                    row.extend([df_inner.loc[j, 'speedup'], df_inner.loc[j, 'efficiency']])
                writer.writerow(row)

    # Plot combined strong scalability (different topologies, same pop size)
    strong_topo_groups = defaultdict(list)
    for csv_file in os.listdir(strong_dir):
        if not csv_file.endswith('.csv'):
            continue
        match = re.match(r'(.*)_pop(\d+)_top(\d+)_strong\.csv', csv_file)
        if match:
            variant = match.group(1).replace('_', '/')
            pop = match.group(2)
            top = match.group(3)
            key = (variant, pop)
            strong_topo_groups[key].append((top, csv_file))

    for (variant, pop), tops in strong_topo_groups.items():
        if len(tops) < 2:
            continue
        fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 6))
        colors = plt.cm.plasma(np.linspace(0, 1, len(tops)))
        markers = ['o', 's', '^', 'D', 'v', 'p']
        for i, (top, csv_file) in enumerate(sorted(tops, key=lambda x: int(x[0]))):
            csv_path = os.path.join(strong_dir, csv_file)
            df = pd.read_csv(csv_path)
            if df.empty:
                continue
            marker = markers[i % len(markers)]
            ax1.plot(df['cpus'], df['speedup'], marker=marker, color=colors[i], label=f'{topology_names[int(top)]}',
                     linewidth=2)
            ax2.plot(df['cpus'], df['efficiency'], marker=marker, color=colors[i], label=f'{topology_names[int(top)]}',
                     linewidth=2)
        ax1.plot(df['cpus'], df['cpus'], '--', color='black', label='Ideal', linewidth=1.5)
        ax1.set_xlabel('CPUs', fontsize=12)
        ax1.set_ylabel('Speedup', fontsize=12)
        ax1.set_title(f'{variant.replace("parallel/", "").replace("_", " ").title()} - Pop {pop} - Strong Speedup',
                      fontsize=14)
        ax1.legend(fontsize=10)
        ax1.grid(True, alpha=0.3)
        ax2.axhline(y=1, linestyle='--', color='grey', label='Ideal', linewidth=1.5)
        ax2.set_xlabel('CPUs', fontsize=12)
        ax2.set_ylabel('Efficiency', fontsize=12)
        ax2.set_title(f'{variant.replace("parallel/", "").replace("_", " ").title()} - Pop {pop} - Strong Efficiency',
                      fontsize=14)
        ax2.legend(fontsize=10)
        ax2.grid(True, alpha=0.3)
        plt.tight_layout()
        plot_path = os.path.join(strong_plots_dir, f'{variant.replace("/", "_")}_pop{pop}_topo_combined_strong.png')
        plt.savefig(plot_path, dpi=600, bbox_inches='tight')
        plt.close()

        # Export combined CSV
        combined_csv_path = os.path.join(strong_dir, f'{variant.replace("/", "_")}_pop{pop}_topo_combined_strong.csv')
        with open(combined_csv_path, 'w', newline='') as f:
            writer = csv.writer(f)
            header = ['cpus']
            for top, _ in sorted(tops, key=lambda x: int(x[0])):
                header.extend([f'speedup_{topology_names[int(top)]}', f'efficiency_{topology_names[int(top)]}'])
            writer.writerow(header)
            cpus_list = df['cpus'].tolist()
            for j, cpu in enumerate(cpus_list):
                row = [cpu]
                for top, csv_file in sorted(tops, key=lambda x: int(x[0])):
                    csv_path_inner = os.path.join(strong_dir, csv_file)
                    df_inner = pd.read_csv(csv_path_inner)
                    row.extend([df_inner.loc[j, 'speedup'], df_inner.loc[j, 'efficiency']])
                writer.writerow(row)

    # Plot combined weak scalability (different pop sizes, same topology)
    weak_pop_groups = defaultdict(list)
    for csv_file in os.listdir(weak_dir):
        if not csv_file.endswith('.csv'):
            continue
        match = re.match(r'(.*)_pop(\d+)_top(\d+)_weak\.csv', csv_file)
        if match:
            variant = match.group(1).replace('_', '/')
            pop = match.group(2)
            top = match.group(3)
            key = (variant, top)
            weak_pop_groups[key].append((pop, csv_file))

    for (variant, top), pops in weak_pop_groups.items():
        if len(pops) < 2:
            continue
        fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 6))
        colors = plt.cm.cividis(np.linspace(0, 1, len(pops)))
        markers = ['o', 's', '^', 'D', 'v', 'p']
        for i, (pop, csv_file) in enumerate(sorted(pops, key=lambda x: int(x[0]))):
            csv_path = os.path.join(weak_dir, csv_file)
            df = pd.read_csv(csv_path)
            if df.empty:
                continue
            marker = markers[i % len(markers)]
            ax1.plot(df['cpus'], df['total_time'], marker=marker, color=colors[i], label=f'Pop {pop}', linewidth=2)
            ax2.plot(df['cpus'], df['speedup'], marker=marker, color=colors[i], label=f'Pop {pop}', linewidth=2)
        ax1.set_xlabel('CPUs', fontsize=12)
        ax1.set_ylabel('Total Time (s)', fontsize=12)
        ax1.set_title(
            f'{variant.replace("parallel/", "").replace("_", " ").title()} - {topology_names[int(top)]} - Weak Time',
            fontsize=14)
        ax1.legend(fontsize=10)
        ax1.grid(True, alpha=0.3)
        ax2.plot(df['cpus'], df['cpus'], '--', color='grey', label='Ideal', linewidth=1.5)
        ax2.set_xlabel('CPUs', fontsize=12)
        ax2.set_ylabel('Speedup', fontsize=12)
        ax2.set_title(
            f'{variant.replace("parallel/", "").replace("_", " ").title()} - {topology_names[int(top)]} - Weak Speedup',
            fontsize=14)
        ax2.legend(fontsize=10)
        ax2.grid(True, alpha=0.3)
        plt.tight_layout()
        plot_path = os.path.join(weak_plots_dir, f'{variant.replace("/", "_")}_top{top}_pop_combined_weak.png')
        plt.savefig(plot_path, dpi=600, bbox_inches='tight')
        plt.close()

        # Export combined CSV
        combined_csv_path = os.path.join(weak_dir, f'{variant.replace("/", "_")}_top{top}_pop_combined_weak.csv')
        with open(combined_csv_path, 'w', newline='') as f:
            writer = csv.writer(f)
            header = ['cpus']
            for pop, _ in sorted(pops, key=lambda x: int(x[0])):
                header.extend([f'time_pop{pop}', f'speedup_pop{pop}', f'efficiency_pop{pop}'])
            writer.writerow(header)
            cpus_list = df['cpus'].tolist()
            for j, cpu in enumerate(cpus_list):
                row = [cpu]
                for pop, csv_file in sorted(pops, key=lambda x: int(x[0])):
                    csv_path_inner = os.path.join(weak_dir, csv_file)
                    df_inner = pd.read_csv(csv_path_inner)
                    row.extend(
                        [df_inner.loc[j, 'total_time'], df_inner.loc[j, 'speedup'], df_inner.loc[j, 'efficiency']])
                writer.writerow(row)

    # Plot combined weak scalability (different topologies, same pop size)
    weak_topo_groups = defaultdict(list)
    for csv_file in os.listdir(weak_dir):
        if not csv_file.endswith('.csv'):
            continue
        match = re.match(r'(.*)_pop(\d+)_top(\d+)_weak\.csv', csv_file)
        if match:
            variant = match.group(1).replace('_', '/')
            pop = match.group(2)
            top = match.group(3)
            key = (variant, pop)
            weak_topo_groups[key].append((top, csv_file))

    for (variant, pop), tops in weak_topo_groups.items():
        if len(tops) < 2:
            continue
        fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 6))
        colors = plt.cm.inferno(np.linspace(0, 1, len(tops)))
        markers = ['o', 's', '^', 'D', 'v', 'p']
        for i, (top, csv_file) in enumerate(sorted(tops, key=lambda x: int(x[0]))):
            csv_path = os.path.join(weak_dir, csv_file)
            df = pd.read_csv(csv_path)
            if df.empty:
                continue
            marker = markers[i % len(markers)]
            ax1.plot(df['cpus'], df['total_time'], marker=marker, color=colors[i], label=f'{topology_names[int(top)]}',
                     linewidth=2)
            ax2.plot(df['cpus'], df['speedup'], marker=marker, color=colors[i], label=f'{topology_names[int(top)]}',
                     linewidth=2)
        ax1.set_xlabel('CPUs', fontsize=12)
        ax1.set_ylabel('Total Time (s)', fontsize=12)
        ax1.set_title(f'{variant.replace("parallel/", "").replace("_", " ").title()} - Pop {pop} - Weak Time',
                      fontsize=14)
        ax1.legend(fontsize=10)
        ax1.grid(True, alpha=0.3)
        ax2.plot(df['cpus'], df['cpus'], '--', color='grey', label='Ideal', linewidth=1.5)
        ax2.set_xlabel('CPUs', fontsize=12)
        ax2.set_ylabel('Speedup', fontsize=12)
        ax2.set_title(f'{variant.replace("parallel/", "").replace("_", " ").title()} - Pop {pop} - Weak Speedup',
                      fontsize=14)
        ax2.legend(fontsize=10)
        ax2.grid(True, alpha=0.3)
        plt.tight_layout()
        plot_path = os.path.join(weak_plots_dir, f'{variant.replace("/", "_")}_pop{pop}_topo_combined_weak.png')
        plt.savefig(plot_path, dpi=600, bbox_inches='tight')
        plt.close()

        # Export combined CSV
        combined_csv_path = os.path.join(weak_dir, f'{variant.replace("/", "_")}_pop{pop}_topo_combined_weak.csv')
        with open(combined_csv_path, 'w', newline='') as f:
            writer = csv.writer(f)
            header = ['cpus']
            for top, _ in sorted(tops, key=lambda x: int(x[0])):
                header.extend([f'time_{topology_names[int(top)]}', f'speedup_{topology_names[int(top)]}',
                               f'efficiency_{topology_names[int(top)]}'])
            writer.writerow(header)
            cpus_list = df['cpus'].tolist()
            for j, cpu in enumerate(cpus_list):
                row = [cpu]
                for top, csv_file in sorted(tops, key=lambda x: int(x[0])):
                    csv_path_inner = os.path.join(weak_dir, csv_file)
                    df_inner = pd.read_csv(csv_path_inner)
                    row.extend(
                        [df_inner.loc[j, 'total_time'], df_inner.loc[j, 'speedup'], df_inner.loc[j, 'efficiency']])
                writer.writerow(row)

    print("Results extracted, CSVs generated, report saved to reports/, plots saved to plots/")

except Exception as e:
    print(f"Error: {e}")
    import traceback

    traceback.print_exc()

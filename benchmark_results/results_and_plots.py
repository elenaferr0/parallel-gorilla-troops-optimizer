import os
import re
import csv
import pandas as pd
import matplotlib.pyplot as plt

base_path = '/home/elena/Documents/projects/hpc_unitn'
variants = ['serial', 'parallel/mpi_island', 'parallel/mpi_master_slave', 'parallel/hybrid_island', 'parallel/hybrid_master_slave', 'parallel/mpi_multi_group_competition']

data = []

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
                comp_time = float(lines[1].split(': ')[1])
        else:
            timing_file = os.path.join(run_path, 'exec_timings_rank_0.log')
            if not os.path.exists(timing_file):
                continue
            with open(timing_file, 'r') as f:
                lines = f.readlines()
                total_time = float(lines[0].split(': ')[1])
                comp_time = float(lines[1].split(': ')[1])
        data.append({
            'variant': variant,
            'pop_size': pop_size,
            'cpus': cpus,
            'threads': threads,
            'topology': topology,
            'total_time': total_time,
            'comp_time': comp_time
        })

# compute serial times
serial_total = {}
serial_comp = {}
for d in data:
    if d['variant'] == 'serial':
        serial_total[d['pop_size']] = d['total_time']
        serial_comp[d['pop_size']] = d['comp_time']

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
            runs.sort(key=lambda x: x['cpus'])
            csv_path = os.path.join(strong_dir, f'{variant.replace("/", "_")}_pop{pop}_top{top}_strong.csv')
            with open(csv_path, 'w', newline='') as f:
                writer = csv.writer(f)
                writer.writerow(['cpus', 'speedup', 'efficiency', 'total_time'])
                for r in runs:
                    writer.writerow([r['cpus'], r['speedup'], r['efficiency'], r['total_time']])

# export CSVs for weak scalability (assuming pop_size varies with cpus)
for variant in variants:
    if variant == 'serial':
        continue
    variant_data = [d for d in data if d['variant'] == variant and 'speedup' in d]
    if not variant_data:
        continue
    topologies = set(d['topology'] for d in variant_data)
    for top in topologies:
        runs = [d for d in variant_data if d['topology'] == top]
        if not runs:
            continue
        runs.sort(key=lambda x: x['cpus'])
        csv_path = os.path.join(weak_dir, f'{variant.replace("/", "_")}_top{top}_weak.csv')
        with open(csv_path, 'w', newline='') as f:
            writer = csv.writer(f)
            writer.writerow(['cpus', 'pop_size', 'total_time', 'speedup', 'efficiency'])
            for r in runs:
                writer.writerow([r['cpus'], r['pop_size'], r['total_time'], r['speedup'], r['efficiency']])

# generate report
report = []
report.append("Benchmark Report")
for variant in variants:
    if variant == 'serial':
        report.append("\nSerial:")
        for d in data:
            if d['variant'] == 'serial':
                report.append(f"  pop_size: {d['pop_size']}, total_time: {d['total_time']:.4f}, comp_time: {d['comp_time']:.4f}")
    else:
        report.append(f"\n{variant}:")
        for d in data:
            if d['variant'] == variant:
                s = f"  pop_size: {d['pop_size']}, cpus: {d['cpus']}, topology: {d['topology']}, total_time: {d['total_time']:.4f}, comp_time: {d['comp_time']:.4f}"
                if 'speedup' in d:
                    s += f", speedup: {d['speedup']:.4f}, efficiency: {d['efficiency']:.4f}"
                report.append(s)

with open(os.path.join(reports_dir, 'report.txt'), 'w') as f:
    f.write('\n'.join(report))

# Plot strong scalability
for csv_file in os.listdir(strong_dir):
    if not csv_file.endswith('.csv'):
        continue
    csv_path = os.path.join(strong_dir, csv_file)
    df = pd.read_csv(csv_path)
    if df.empty:
        continue
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12, 5))
    ax1.plot(df['cpus'], df['speedup'], marker='o')
    ax1.set_xlabel('CPUs')
    ax1.set_ylabel('Speedup')
    ax1.set_title(f'Strong Scalability - Speedup\n{csv_file[:-4]}')
    ax1.grid(True)
    ax2.plot(df['cpus'], df['efficiency'], marker='o')
    ax2.set_xlabel('CPUs')
    ax2.set_ylabel('Efficiency')
    ax2.set_title(f'Strong Scalability - Efficiency\n{csv_file[:-4]}')
    ax2.grid(True)
    plt.tight_layout()
    plot_path = os.path.join(plots_dir, f'{csv_file.replace(".csv", "")}.png')
    plt.savefig(plot_path)
    plt.close()

# Plot weak scalability
for csv_file in os.listdir(weak_dir):
    if not csv_file.endswith('.csv'):
        continue
    csv_path = os.path.join(weak_dir, csv_file)
    df = pd.read_csv(csv_path)
    if df.empty:
        continue
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12, 5))
    ax1.plot(df['cpus'], df['total_time'], marker='o')
    ax1.set_xlabel('CPUs')
    ax1.set_ylabel('Total Time (s)')
    ax1.set_title(f'Weak Scalability - Time\n{csv_file[:-4]}')
    ax1.grid(True)
    ax2.plot(df['cpus'], df['speedup'], marker='o')
    ax2.set_xlabel('CPUs')
    ax2.set_ylabel('Speedup')
    ax2.set_title(f'Weak Scalability - Speedup\n{csv_file[:-4]}')
    ax2.grid(True)
    plt.tight_layout()
    plot_path = os.path.join(plots_dir, f'{csv_file.replace(".csv", "")}.png')
    plt.savefig(plot_path)
    plt.close()

print("Results extracted, CSVs generated, report saved to reports/, plots saved to plots/")

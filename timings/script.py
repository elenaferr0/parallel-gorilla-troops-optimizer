#!/usr/bin/env python3
# filepath: /home/elena/Documents/projects/hpc_unitn/timings/script.py
import re
import glob
import os
import json
import argparse
from collections import defaultdict
import numpy as np
import matplotlib.pyplot as plt

file_dir = os.path.dirname(os.path.abspath(__file__))

# --- helpers ---

def normalize_token(t):
    return t.replace('_', '-')


def split_main_sub(path):
    # drop wrapper tokens like 'iteration' and 'island' and numeric tokens
    parts = [normalize_token(p) for p in path.split('/') if p and p not in ('iteration', 'island') and not p.isdigit()]
    if not parts:
        return None, None
    main = parts[0]
    sub = parts[1] if len(parts) > 1 else None
    return main, sub


# escape '[' but ']' is not special outside a character class so no need to escape it
m_re = re.compile(r'\[rank (\d+)] \[tick] (.+): ([\d.]+) s')


def parse_log_lines(lines):
    """
    Parse log lines (list of strings) and return durations_per_path: dict(path -> list of durations)
    """
    active_starts = defaultdict(list)
    durations_per_path = defaultdict(list)

    for line in lines:
        m = m_re.match(line.strip())
        if not m:
            continue
        event_full = m.group(2).strip()
        time = float(m.group(3))

        # we only handle explicit start/end events
        if '/' not in event_full:
            continue
        # last token should be start or end
        tokens = event_full.rsplit('/', 1)
        if len(tokens) != 2:
            continue
        path_part, action = tokens
        action = action.strip()
        if action == 'start':
            active_starts[path_part].append(time)
        elif action == 'end':
            if active_starts[path_part]:
                start = active_starts[path_part].pop()
                durations_per_path[path_part].append(time - start)
            else:
                # unmatched end -- ignore
                continue
    return durations_per_path


def aggregate_durations(durations_per_path):
    """Aggregate durations by main and sub levels.

    Returns two dicts:
      - main_durations: main -> list of durations
      - sub_durations: main -> { sub -> list of durations }
    """
    main_durations = defaultdict(list)
    sub_durations = defaultdict(lambda: defaultdict(list))

    for path, dlist in durations_per_path.items():
        main, sub = split_main_sub(path)
        if main is None:
            continue
        main_durations[main].extend(dlist)
        if sub:
            sub_durations[main][sub].extend(dlist)
    return main_durations, sub_durations


def compute_means_from_lists(dict_of_lists):
    """Compute mean for each key where the value is a list of numbers."""
    out = {}
    for k, v in dict_of_lists.items():
        if v:
            out[k] = float(np.mean(v))
    return out


def save_stats(stats, out_path):
    # ensure JSON serializable by converting numpy floats etc.
    def convert(obj):
        if isinstance(obj, np.floating):
            return float(obj)
        if isinstance(obj, np.integer):
            return int(obj)
        if isinstance(obj, dict):
            return {k: convert(v) for k, v in obj.items()}
        if isinstance(obj, (list, tuple)):
            return [convert(x) for x in obj]
        return obj
    with open(out_path, 'w') as f:
        json.dump(convert(stats), f, indent=2)


def load_stats(in_path):
    with open(in_path, 'r') as f:
        return json.load(f)


def plot_from_stats(stats, out_dir=None):
    # stats contains 'main' and 'sub' structures with lists of durations
    if out_dir is None:
        out_dir = file_dir
    os.makedirs(out_dir, exist_ok=True)

    main_lists = stats.get('main', {})
    sub_lists = stats.get('sub', {})

    # compute mean durations for main levels
    mean_main = {k: float(np.mean(v)) for k, v in main_lists.items() if v}
    if mean_main:
        # sort for nicer plotting
        items = sorted(mean_main.items(), key=lambda x: x[1], reverse=True)
        labels, values = zip(*items)
        plt.figure(figsize=(10, 6))
        plt.bar(labels, values)
        plt.xticks(rotation=45)
        plt.ylabel('Average duration (s)')
        plt.title('Average durations by main stage (all ranks & iterations)')
        plt.tight_layout()
        out_path = os.path.join(out_dir, 'stages_timing_main_levels.png')
        plt.savefig(out_path)
        plt.close()
        print(f"Saved `{out_path}`")

    # per-main sublevel plots (e.g. exploration -> R1/R2/R3)
    for main, subs in sub_lists.items():
        mean_sub = {s: float(np.mean(v)) for s, v in subs.items() if v}
        if not mean_sub:
            continue
        items = sorted(mean_sub.items(), key=lambda x: x[1], reverse=True)
        labels, values = zip(*items)
        plt.figure(figsize=(10, 6))
        plt.bar(labels, values)
        plt.xticks(rotation=45)
        plt.ylabel('Average duration (s)')
        plt.title(f'Average durations for {main} sub-levels (all ranks & iterations)')
        plt.tight_layout()
        safe_name = main.replace(' ', '_').replace('/', '_')
        out_path = os.path.join(out_dir, f'stages_timing_{safe_name}_sublevels.png')
        plt.savefig(out_path)
        plt.close()
        print(f"Saved `{out_path}`")


def collect_stats_from_logs(log_dir):
    log_files = glob.glob(os.path.join(log_dir, '*.log'))
    if not log_files:
        print(f'No .log files found in {log_dir}')
    # combine all logs together
    total_durations = defaultdict(list)
    for log_file in log_files:
        print(f"Processing {log_file}")
        with open(log_file, 'r') as f:
            lines = f.readlines()
        durations_per_path = parse_log_lines(lines)
        for k, v in durations_per_path.items():
            total_durations[k].extend(v)

    main_durations, sub_durations = aggregate_durations(total_durations)

    # Convert defaultdicts to normal dicts with lists
    main_out = {k: list(v) for k, v in main_durations.items()}
    sub_out = {k: {sk: list(sv) for sk, sv in subv.items()} for k, subv in sub_durations.items()}

    return {'main': main_out, 'sub': sub_out}


def build_means(stats):
    main_means = {k: float(np.mean(v)) for k, v in stats.get('main', {}).items() if v}
    sub_means = {k: {sk: float(np.mean(sv)) for sk, sv in subv.items() if sv} for k, subv in stats.get('sub', {}).items()}
    return {'main_means': main_means, 'sub_means': sub_means}


def main():
    parser = argparse.ArgumentParser(description='Collect and plot timing stats.')
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--export', '-e', metavar='OUT_JSON', help='Parse .log files and export stats to JSON')
    group.add_argument('--plot', '-p', metavar='IN_JSON', help='Read exported stats JSON and generate plots')
    parser.add_argument('--log-dir', '-l', default=file_dir, help='Directory containing .log files (used with --export)')
    parser.add_argument('--out-dir', '-o', default=file_dir, help='Directory to write outputs (plots or exported JSON)')

    args = parser.parse_args()

    if args.export:
        stats = collect_stats_from_logs(args.log_dir)
        out_path = args.export
        # if out path is a directory, write default filename inside it
        if os.path.isdir(out_path):
            out_path = os.path.join(out_path, 'stages_timing_stats.json')
        os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
        save_stats(stats, out_path)
        print(f"Exported stats to {out_path}")

    elif args.plot:
        stats = load_stats(args.plot)
        # allow the stats file to contain raw lists (as exported) or means
        # if it's raw lists, plotting function will compute means itself
        plot_from_stats(stats, out_dir=args.out_dir)


if __name__ == '__main__':
    main()

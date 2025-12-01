import pandas as pd
import matplotlib.pyplot as plt
import re
import glob
import os

# Get all log files in the current directory (assuming .log extension)
file_dir = os.path.dirname(os.path.abspath(__file__))
log_files = glob.glob(os.path.join(file_dir, '*.log'))

for idx, log_file in enumerate(log_files):
    print(f"Processing {log_file}")
    # Read log file as text
    with open(log_file, 'r') as f:
        lines = f.readlines()

    # Parse log lines to extract rank, iteration, event, time
    parsed_data = []
    for line in lines:
        match = re.match(r'\[rank (\d+)\] \[tick\] iteration (\d+) (.+): ([\d.]+) s', line.strip())
        if match:
            rank, iteration, event, time = match.groups()
            parsed_data.append({
                'rank': int(rank),
                'iteration': int(iteration),
                'event': event.strip(),
                'time': float(time)
            })

    print(f"Parsed {len(parsed_data)} lines")
    # Convert to DataFrame
    df_parsed = pd.DataFrame(parsed_data)

    # Pivot to get times per rank/iteration
    df_pivot = df_parsed.pivot_table(index=['rank', 'iteration'], columns='event', values='time')
    print(f"Pivot shape: {df_pivot.shape}")
    print(f"Columns: {list(df_pivot.columns)}")

    # Handle averaging and plotting based on file type
    if 'timing_ms' in log_file:
        # Define operations for ms
        df_pivot['gather_alloc'] = df_pivot.get('gather alloc', df_pivot.get('start', 0)) - df_pivot.get('start', 0)
        df_pivot['gather'] = df_pivot.get('gather start', 0) - df_pivot.get('gather alloc', 0)
        df_pivot['pack'] = df_pivot.get('pack start', 0) - df_pivot.get('gather start', 0)
        df_pivot['scatter'] = df_pivot.get('scatter done', 0) - df_pivot.get('pack start', 0)
        df_pivot['silverback_update'] = df_pivot.get('silverback update done', 0) - df_pivot.get('silverback update start', 0)
        df_pivot['unpack'] = df_pivot.get('unpack done', 0) - df_pivot.get('unpack start', 0)
        operations = ['gather_alloc', 'gather', 'pack', 'scatter', 'silverback_update', 'unpack']

        # Separate rank 0
        df_rank0 = df_pivot[df_pivot.index.get_level_values('rank') == 0]
        if not df_rank0.empty:
            averages_rank0 = df_rank0[operations].mean()
            averages_rank0.plot(kind='bar', figsize=(10, 6))
            plt.title('Average Operation Durations for timing_ms Rank 0')
            plt.ylabel('Time (s)')
            plt.xlabel('Operation')
            plt.xticks(rotation=45)
            plt.savefig('timing_ms_rank0.png')
            plt.close()

        # Average other ranks
        df_others = df_pivot[df_pivot.index.get_level_values('rank') != 0]
        if not df_others.empty:
            averages_others = df_others[operations].mean()
            averages_others.plot(kind='bar', figsize=(10, 6))
            plt.title('Average Operation Durations for timing_ms Other Ranks')
            plt.ylabel('Time (s)')
            plt.xlabel('Operation')
            plt.xticks(rotation=45)
            plt.savefig('timing_ms_others.png')
            plt.close()

    elif 'timing_island' in log_file:
        # Calculate durations for each operation
        df_pivot['exploration'] = df_pivot['exploration end'] - df_pivot['exploration start']
        df_pivot['first_boundary_check'] = df_pivot['first boundary_check end'] - df_pivot['first boundary_check start']
        df_pivot['first_group_formation'] = df_pivot['first group_formation end'] - df_pivot['first group_formation start']
        df_pivot['column_mean'] = df_pivot['column_mean end'] - df_pivot['column_mean start']
        df_pivot['exploitation'] = df_pivot['exploitation end'] - df_pivot['exploitation start']
        df_pivot['second_boundary_check'] = df_pivot['second boundary_check end'] - df_pivot['second boundary_check start']
        df_pivot['second_group_formation'] = df_pivot['second group_formation end'] - df_pivot['second group_formation start']

        operations = ['exploration', 'first_boundary_check', 'first_group_formation', 'column_mean', 'exploitation', 'second_boundary_check', 'second_group_formation']

        # Average all ranks
        averages = df_pivot[operations].mean()
        mins = df_pivot[operations].min()
        maxs = df_pivot[operations].max()
        print(f"Averages: {averages}")
        print(f"Mins: {mins}")
        print(f"Maxs: {maxs}")
        # Plot for averages with error bars
        fig, ax = plt.subplots(figsize=(12, 6))
        averages.plot(kind='bar', ax=ax)
        plt.title('Average Operation Durations for timing_island (All Ranks)')
        plt.ylabel('Time (s)')
        plt.xlabel('Operation')
        plt.xticks(rotation=90)
        plt.savefig('timing_island_mean.png')
        plt.close()

        # Plot for mins
        fig, ax = plt.subplots(figsize=(12, 6))
        mins.plot(kind='bar', ax=ax, color='blue')
        plt.title('Minimum Operation Durations for timing_island (All Ranks)')
        plt.ylabel('Time (s)')
        plt.xlabel('Operation')
        plt.xticks(rotation=90)
        plt.savefig('timing_island_min.png')
        plt.close()

        # Plot for maxs
        fig, ax = plt.subplots(figsize=(12, 6))
        maxs.plot(kind='bar', ax=ax, color='red')
        plt.title('Maximum Operation Durations for timing_island (All Ranks)')
        plt.ylabel('Time (s)')
        plt.xlabel('Operation')
        plt.xticks(rotation=90)
        plt.savefig('timing_island_max.png')
        plt.close()

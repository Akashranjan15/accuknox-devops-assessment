#!/usr/bin/env python3

import time
import os
import shutil
import logging
from pathlib import Path

# Configuration
CPU_THRESHOLD = 80
MEMORY_THRESHOLD = 80
DISK_THRESHOLD = 80
PROCESS_THRESHOLD = 500
CHECK_INTERVAL = 10

# Log file configuration
LOG_FILE = Path(__file__).resolve().parent / "system_health.log"

logging.basicConfig(
    filename=LOG_FILE,
    level=logging.WARNING,
    format="%(asctime)s - %(levelname)s - %(message)s"
)


# Read CPU statistics
def read_cpu_stats():
    with open("/proc/stat", "r") as file:
        line = file.readline()

    values = line.split()
    numbers = [int(value) for value in values[1:]]

    idle = numbers[3] + numbers[4]
    total = sum(numbers[:8])

    return total, idle


# Calculate CPU utilization
def get_cpu_usage():
    total1, idle1 = read_cpu_stats()

    time.sleep(1)

    total2, idle2 = read_cpu_stats()

    total_diff = total2 - total1
    idle_diff = idle2 - idle1

    if total_diff <= 0:
        raise RuntimeError("Unable to calculate CPU usage")

    cpu_usage = ((total_diff - idle_diff) / total_diff) * 100

    return max(0.0, min(100.0, cpu_usage))


# Calculate memory utilization
def get_memory_usage():
    memory = {}

    with open("/proc/meminfo", "r") as file:
        for line in file:
            parts = line.split()

            if len(parts) >= 2:
                memory[parts[0].rstrip(":")] = int(parts[1])

    total = memory["MemTotal"]
    available = memory["MemAvailable"]

    used = total - available

    return (used / total) * 100


# Calculate disk utilization
def get_disk_usage():
    disk = shutil.disk_usage("/")

    return (disk.used / disk.total) * 100


# Count running system processes
def get_process_count():
    processes = [
        entry for entry in os.listdir("/proc")
        if entry.isdigit()
    ]

    return len(processes)


# Check configured thresholds
def check_threshold(name, value, threshold, unit="%"):
    if value > threshold:
        message = (
            f"{name} exceeded threshold: "
            f"{value:.2f}{unit} > {threshold}{unit}"
        )

        print(f"[ALERT] {message}")
        logging.warning(message)

    else:
        print(f"[OK] {name}: {value:.2f}{unit}")


# Main monitoring function
def monitor_system():
    print("System Health Monitor Started")
    print(f"Log file: {LOG_FILE}")
    print("Press Ctrl+C to stop monitoring")

    while True:
        try:
            cpu = get_cpu_usage()
            memory = get_memory_usage()
            disk = get_disk_usage()
            processes = get_process_count()

            print("\n" + "=" * 45)
            print(time.strftime("%Y-%m-%d %H:%M:%S"))
            print("=" * 45)

            check_threshold("CPU Usage", cpu, CPU_THRESHOLD)
            check_threshold("Memory Usage", memory, MEMORY_THRESHOLD)
            check_threshold("Disk Usage", disk, DISK_THRESHOLD)

            check_threshold(
                "Process Count",
                processes,
                PROCESS_THRESHOLD,
                " processes"
            )

        except (OSError, ValueError, KeyError, RuntimeError) as error:
            print(f"[ERROR] {error}")
            logging.error(str(error))

        time.sleep(CHECK_INTERVAL)


# Program entry point
if __name__ == "__main__":
    try:
        monitor_system()

    except KeyboardInterrupt:
        print("\nSystem Health Monitor Stopped")

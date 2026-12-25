#!/usr/bin/env bash
set -euo pipefail

# Read only system inventory. Do not inspect home directories or application data.
if [[ ! -r /etc/os-release ]]; then
  printf '%s\n' 'Inspection stopped: /etc/os-release is unavailable.' >&2
  exit 1
fi

# shellcheck disable=SC1091
source /etc/os-release
mem_total_kib="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
mem_available_kib="$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)"
root_free_kib="$(df -Pk / | awk 'NR == 2 {print $4}')"
network_states='unavailable'
if command -v ip >/dev/null 2>&1; then
  network_states="$(ip -brief link show | awk '{print $1 ":" $2}' | paste -sd ',' -)"
fi

to_gib() {
  awk -v kib="$1" 'BEGIN {printf "%.1f", kib / 1048576}'
}

printf '%s\n' 'Read-only Linux system preflight'
printf 'Distribution: %s\n' "${PRETTY_NAME:-unknown}"
printf 'Kernel: %s\n' "$(uname -r)"
printf 'Architecture: %s\n' "$(uname -m)"
printf 'CPU threads: %s\n' "$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf unknown)"
printf 'Memory total GiB: %s\n' "$(to_gib "$mem_total_kib")"
printf 'Memory available GiB: %s\n' "$(to_gib "$mem_available_kib")"
printf 'Root filesystem free GiB: %s\n' "$(to_gib "$root_free_kib")"
printf 'Network interface states: %s\n' "$network_states"
printf '%s\n' 'Read only: yes' 'Output file created: no' 'User files inspected: no' 'Apps inspected or changed: no'

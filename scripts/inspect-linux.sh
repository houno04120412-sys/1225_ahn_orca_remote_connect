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

wsl_env='no'
if [[ -n "${WSL_DISTRO_NAME:-}" ]] || grep -qi microsoft /proc/version 2>/dev/null; then
  wsl_env='yes'
fi
tailscale_cli='absent'
if command -v tailscale >/dev/null 2>&1; then
  tailscale_cli='present'
fi
first_nameserver='unavailable'
if [[ -r /etc/resolv.conf ]]; then
  detected_nameserver="$(awk '$1 == "nameserver" {print $2; exit}' /etc/resolv.conf 2>/dev/null || true)"
  if [[ -n "$detected_nameserver" ]]; then
    first_nameserver="$detected_nameserver"
  fi
fi
tailnet_route='absent'
if command -v ip >/dev/null 2>&1 && ip route 2>/dev/null | grep -qE '(^|[[:space:]])100\.'; then
  tailnet_route='present'
fi

printf '%s\n' 'Read-only Linux system preflight'
printf 'Distribution: %s\n' "${PRETTY_NAME:-unknown}"
printf 'Kernel: %s\n' "$(uname -r)"
printf 'Architecture: %s\n' "$(uname -m)"
printf 'CPU threads: %s\n' "$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf unknown)"
printf 'Memory total GiB: %s\n' "$(to_gib "$mem_total_kib")"
printf 'Memory available GiB: %s\n' "$(to_gib "$mem_available_kib")"
printf 'Root filesystem free GiB: %s\n' "$(to_gib "$root_free_kib")"
printf 'Network interface states: %s\n' "$network_states"
printf 'WSL environment: %s\n' "$wsl_env"
printf 'Tailscale CLI: %s\n' "$tailscale_cli"
printf 'DNS nameserver: %s\n' "$first_nameserver"
printf 'Tailnet 100.x route: %s\n' "$tailnet_route"
printf '%s\n' 'Read only: yes' 'Output file created: no' 'User files inspected: no' 'Apps inspected or changed: no'

#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
output="$(bash "$repo_root/scripts/inspect-linux.sh")"

for field in 'Distribution:' 'Kernel:' 'Architecture:' 'CPU threads:' 'Memory total GiB:' 'Root filesystem free GiB:' 'WSL environment:' 'Tailscale CLI:' 'DNS nameserver:' 'Tailnet 100.x route:' 'Read only: yes' 'Output file created: no' 'User files inspected: no' 'Apps inspected or changed: no'; do
  if [[ "$output" != *"$field"* ]]; then
    printf 'FAIL: missing expected output field: %s\n' "$field" >&2
    exit 1
  fi
done

printf '%s\n' 'PASS: Linux preflight reports system fields and read-only boundaries.'

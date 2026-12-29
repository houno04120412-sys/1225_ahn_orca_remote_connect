#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
script="$repo_root/scripts/check-network-linux.sh"

bash -n "$script"

output="$(bash "$script")"
for field in \
  'Read-only Linux network and Tailscale check' \
  'WSL environment:' \
  'Tailscale CLI:' \
  'Tailscale running:' \
  'Tailscale DNS enabled:' \
  'Tailscale MagicDNS:' \
  'Tailscale resolvers:' \
  'DNS nameservers:' \
  'DNS search domains:' \
  'Tailnet route count:' \
  'Orca probe:' \
  'Findings:' \
  'Read only: yes' \
  'Output file created: no' \
  'System changes: no'; do
  if [[ "$output" != *"$field"* ]]; then
    printf 'FAIL: missing expected output field: %s\n' "$field" >&2
    exit 1
  fi
done

help_output="$(bash "$script" --help)"
if [[ "$help_output" != *'Usage:'* ]]; then
  printf '%s\n' 'FAIL: --help did not print usage.' >&2
  exit 1
fi

probe_output="$(bash "$script" --probe-host 127.0.0.1 --orca-port 1)"
if [[ "$probe_output" != *'Orca probe: unreachable'* ]]; then
  printf '%s\n' 'FAIL: closed local port probe should be reported as unreachable.' >&2
  exit 1
fi
if [[ "$probe_output" != *'[WARN] OrcaPort'* ]]; then
  printf '%s\n' 'FAIL: unreachable Orca port should produce a WARN finding.' >&2
  exit 1
fi

# Static guard: the Linux check script must stay read-only.
if grep -nE '(^|[^[:alnum:]_])(systemctl|resolvectl|nmcli|iptables|ufw|nft)[[:space:]]|tailscale (up|set|down|logout)|ip route (add|del|replace)|sed -i|(^|[^[:alnum:]_])(rm|mv|tee)[[:space:]]' "$script" >/dev/null; then
  printf '%s\n' 'FAIL: check-network-linux.sh contains a mutating command.' >&2
  exit 1
fi
if grep -nE '>>?[[:space:]]*/etc/' "$script" >/dev/null; then
  printf '%s\n' 'FAIL: check-network-linux.sh writes to /etc.' >&2
  exit 1
fi

printf '%s\n' 'PASS: check-network-linux.sh parses, reports read-only network fields, and contains no mutating commands.'

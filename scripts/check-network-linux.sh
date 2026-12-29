#!/usr/bin/env bash
set -euo pipefail

# Read-only network and Tailscale check for Linux laptops and WSL.
# Does not change DNS, routes, Tailscale, firewall, or Orca settings.

probe_host=''
orca_port=''

while [[ $# -gt 0 ]]; do
  case "$1" in
    --probe-host)
      [[ $# -ge 2 ]] || { printf '%s\n' 'Missing value for --probe-host' >&2; exit 2; }
      probe_host="$2"
      shift 2
      ;;
    --orca-port)
      [[ $# -ge 2 ]] || { printf '%s\n' 'Missing value for --orca-port' >&2; exit 2; }
      orca_port="$2"
      shift 2
      ;;
    -h|--help)
      printf '%s\n' 'Usage: check-network-linux.sh [--probe-host HOST --orca-port PORT]'
      printf '%s\n' 'Read-only check. Optional TCP probe only when both flags are given.'
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      exit 2
      ;;
  esac
done

required_resolvers=('8.8.8.8' '8.8.4.4' '1.1.1.1' '1.0.0.1')
tailscale_dns_ip='100.100.100.100'

wsl_env='no'
if [[ -n "${WSL_DISTRO_NAME:-}" ]] || grep -qi microsoft /proc/version 2>/dev/null; then
  wsl_env='yes'
fi

tailscale_cli='absent'
if command -v tailscale >/dev/null 2>&1; then
  tailscale_cli='present'
fi

nameservers=()
search_domains=()
if [[ -r /etc/resolv.conf ]]; then
  while IFS= read -r line; do
    line="${line%%#*}"
    if [[ "$line" =~ ^[[:space:]]*nameserver[[:space:]]+([^[:space:]]+) ]]; then
      nameservers+=("${BASH_REMATCH[1]}")
    elif [[ "$line" =~ ^[[:space:]]*(search|domain)[[:space:]]+(.+)$ ]]; then
      for token in ${BASH_REMATCH[2]}; do
        search_domains+=("$token")
      done
    fi
  done < /etc/resolv.conf
fi

tailnet_routes=0
if command -v ip >/dev/null 2>&1; then
  tailnet_routes="$(ip route 2>/dev/null | grep -cE '(^|[[:space:]])100\.' || true)"
fi

tailscale_running='unknown'
tailscale_dns_enabled='unknown'
tailscale_magicdns='unknown'
tailscale_resolvers=()
if [[ "$tailscale_cli" == 'present' ]]; then
  if status_text="$(tailscale status 2>&1)"; then
    tailscale_running='yes'
  else
    tailscale_running='no'
    status_text=''
  fi
  if dns_text="$(tailscale dns status 2>&1)"; then
    if grep -q 'Tailscale DNS: enabled' <<<"$dns_text"; then
      tailscale_dns_enabled='yes'
    else
      tailscale_dns_enabled='no'
    fi
    if grep -q 'MagicDNS: enabled' <<<"$dns_text"; then
      tailscale_magicdns='yes'
    else
      tailscale_magicdns='no'
    fi
    in_resolvers='no'
    while IFS= read -r line; do
      trimmed="$(printf '%s' "$line" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
      if [[ "$trimmed" == "Resolvers (in preference order):" ]]; then
        in_resolvers='yes'
        continue
      fi
      if [[ "$in_resolvers" == 'yes' ]]; then
        if [[ -z "$trimmed" ]]; then
          break
        fi
        if [[ "$trimmed" =~ ^-[[:space:]]*([0-9a-fA-F:.]+)$ ]]; then
          tailscale_resolvers+=("${BASH_REMATCH[1]}")
        fi
      fi
    done <<<"$dns_text"
  else
    tailscale_dns_enabled='unknown'
    tailscale_magicdns='unknown'
  fi
fi

findings=()
add_finding() {
  local level="$1" area="$2" message="$3" action="$4"
  findings+=("[$level] $area: $message")
  if [[ -n "$action" && "$action" != 'No action.' ]]; then
    findings+=("  next: $action")
  fi
}

suffix_present='no'
for domain in "${search_domains[@]:-}"; do
  if [[ "$domain" == *.ts.net ]]; then
    suffix_present='yes'
  fi
done

if [[ "$tailscale_cli" == 'absent' ]]; then
  if [[ "$wsl_env" == 'yes' ]]; then
    add_finding 'WARN' 'Tailscale' 'Tailscale CLI is not installed in WSL (expected); WSL uses the Windows host Tailnet route.' 'Verify Tailscale on Windows with check-network.ps1 and confirm the 100.x route below.'
  else
    add_finding 'WARN' 'Tailscale' 'Tailscale CLI was not found; tier-1 tailnet path is unverified.' 'Install Tailscale from the official source after approval, sign in, then rerun this check.'
  fi
elif [[ "$tailscale_running" == 'yes' ]]; then
  add_finding 'OK' 'Tailscale' 'Tailscale status is available.' 'No action.'
else
  add_finding 'FAIL' 'Tailscale' 'Tailscale status failed.' 'Open Tailscale and sign in; do not change firewall or router ports.'
fi

if [[ "$tailscale_cli" == 'present' && "$tailscale_dns_enabled" != 'unknown' ]]; then
  if [[ "$tailscale_dns_enabled" == 'yes' && "$tailscale_magicdns" == 'yes' ]]; then
    add_finding 'OK' 'TailscaleDns' 'Tailscale DNS and MagicDNS are enabled.' 'No action.'
  else
    add_finding 'WARN' 'TailscaleDns' "Tailscale DNS enabled=$tailscale_dns_enabled, MagicDNS=$tailscale_magicdns." 'Check Tailscale DNS and MagicDNS settings after approval. See docs/TAILSCALE_DNS.md.'
  fi
  missing=()
  for required in "${required_resolvers[@]}"; do
    found='no'
    for resolver in "${tailscale_resolvers[@]:-}"; do
      if [[ "$resolver" == "$required" ]]; then
        found='yes'
      fi
    done
    if [[ "$found" == 'no' ]]; then
      missing+=("$required")
    fi
  done
  if [[ ${#missing[@]} -eq 0 ]]; then
    add_finding 'OK' 'TailscaleResolvers' 'Required global resolvers 8.8.8.8, 8.8.4.4, 1.1.1.1, 1.0.0.1 are present.' 'No action.'
  else
    add_finding 'WARN' 'TailscaleResolvers' "Missing global resolvers: ${missing[*]}" 'Add the required resolvers and enable Override DNS servers in the admin console after approval. See docs/TAILSCALE_DNS.md.'
  fi
fi

if [[ ${#nameservers[@]} -gt 0 ]]; then
  add_finding 'OK' 'ResolvConf' "resolv.conf nameserver(s): ${nameservers[*]}" 'No action.'
else
  add_finding 'WARN' 'ResolvConf' 'resolv.conf has no nameserver entry.' 'Check network and WSL DNS settings after approval; do not overwrite /etc/resolv.conf manually unless approved.'
fi

if [[ "$suffix_present" == 'yes' ]]; then
  add_finding 'OK' 'DnsSearch' "resolv.conf search domain(s) include a tailnet suffix: ${search_domains[*]}" 'No action.'
elif [[ "$wsl_env" == 'yes' ]]; then
  add_finding 'WARN' 'DnsSearch' 'resolv.conf has no tailnet search suffix in WSL.' 'Confirm Tailscale MagicDNS on Windows and WSL networking. See docs/TAILSCALE_DNS.md.'
else
  add_finding 'WARN' 'DnsSearch' 'resolv.conf has no tailnet search suffix.' 'Confirm MagicDNS is enabled and this device uses Tailscale DNS. See docs/TAILSCALE_DNS.md.'
fi

if [[ "$tailnet_routes" -gt 0 ]]; then
  add_finding 'OK' 'TailnetRoute' "Tailnet 100.x routes present: $tailnet_routes" 'No action.'
else
  add_finding 'WARN' 'TailnetRoute' 'No 100.x tailnet route found in ip route.' 'Confirm Tailscale is running on this device (or on the Windows host for WSL). See docs/TROUBLESHOOTING.md.'
fi

orca_probe='not requested'
if [[ -n "$probe_host" && -n "$orca_port" ]]; then
  if [[ ! "$orca_port" =~ ^[0-9]+$ ]]; then
    printf '%s\n' 'Invalid --orca-port: must be numeric.' >&2
    exit 2
  fi
  if [[ ! "$probe_host" =~ ^[A-Za-z0-9._:-]+$ ]]; then
    printf '%s\n' 'Invalid --probe-host: use a hostname or IP address only.' >&2
    exit 2
  fi
  if timeout 3 bash -c "exec 3<>/dev/tcp/$probe_host/$orca_port" >/dev/null 2>&1; then
    orca_probe='reachable'
    add_finding 'OK' 'OrcaPort' "TCP $probe_host:$orca_port is reachable." 'No action.'
  else
    orca_probe='unreachable'
    add_finding 'WARN' 'OrcaPort' "TCP $probe_host:$orca_port is not reachable." 'Verify the host Orca is running, the port is current, and Tailscale serve targets the current runtime port. Use tier-2 Orca Relay if the direct path is down.'
  fi
fi

printf '%s\n' 'Read-only Linux network and Tailscale check'
printf 'WSL environment: %s\n' "$wsl_env"
printf 'Tailscale CLI: %s\n' "$tailscale_cli"
printf 'Tailscale running: %s\n' "$tailscale_running"
printf 'Tailscale DNS enabled: %s\n' "$tailscale_dns_enabled"
printf 'Tailscale MagicDNS: %s\n' "$tailscale_magicdns"
printf 'Tailscale resolvers: %s\n' "${tailscale_resolvers[*]:-}"
printf 'DNS nameservers: %s\n' "${nameservers[*]:-}"
printf 'DNS search domains: %s\n' "${search_domains[*]:-}"
printf 'Tailnet route count: %s\n' "$tailnet_routes"
printf 'Orca probe: %s\n' "$orca_probe"
printf '%s\n' 'Findings:'
for finding in "${findings[@]}"; do
  printf '%s\n' "$finding"
done
printf '%s\n' 'Read only: yes' 'Output file created: no' 'System changes: no'

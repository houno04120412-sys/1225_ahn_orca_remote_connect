[CmdletBinding()]
param(
    [switch] $AsJson,
    [switch] $SkipResolve,
    [switch] $SkipWsl,
    [string] $ProbeHost = '',
    [int] $OrcaPort = 0,
    [string] $TailscaleExe = ''
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8
$OutputEncoding = $utf8

$requiredResolvers = @('8.8.8.8', '8.8.4.4', '1.1.1.1', '1.0.0.1')
$tailscaleDnsIp = '100.100.100.100'

function Find-TailscaleExe {
    param([string] $RequestedPath)
    if ($RequestedPath -and (Test-Path -LiteralPath $RequestedPath)) {
        return [string]$RequestedPath
    }
    $command = Get-Command -Name 'tailscale.exe' -ErrorAction SilentlyContinue
    if ($null -ne $command) {
        return [string]$command.Source
    }
    $candidates = @()
    if ($env:ProgramFiles) {
        $candidates += (Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe')
    }
    $programFilesX86 = [System.Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
    if ($programFilesX86) {
        $candidates += (Join-Path $programFilesX86 'Tailscale\tailscale.exe')
    }
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            return [string]$candidate
        }
    }
    return ''
}

function Invoke-ReadOnlyTool {
    param(
        [string] $FilePath,
        [string[]] $Arguments
    )
    $lines = @()
    $exitCode = 0
    try {
        $raw = & $FilePath @Arguments 2>&1
        $exitCode = $LASTEXITCODE
        foreach ($item in @($raw)) {
            $lines += [string]$item
        }
    }
    catch {
        $exitCode = 1
        $lines += [string]$_.Exception.Message
    }
    return [pscustomobject]@{
        ExitCode = [int]$exitCode
        Lines = @($lines)
    }
}

function Get-TailscaleStatusInfo {
    param([string] $ExePath)
    $info = [pscustomobject]@{
        Present = $false
        Running = $false
        SelfIpv4 = ''
        OnlinePeers = 0
        DirectPeers = 0
        RelayPeers = 0
        Detail = 'Tailscale CLI not found.'
    }
    if (-not $ExePath) {
        return $info
    }
    $info.Present = $true
    $run = Invoke-ReadOnlyTool -FilePath $ExePath -Arguments @('status', '--json')
    if ($run.ExitCode -ne 0) {
        $info.Detail = ($run.Lines -join ' ').Trim()
        return $info
    }
    try {
        $parsed = ($run.Lines -join "`n") | ConvertFrom-Json
        $backend = ''
        if ($null -ne $parsed.PSObject.Properties['BackendState']) {
            $backend = [string]$parsed.BackendState
        }
        $info.Running = ($backend -eq 'Running')
        if ($null -ne $parsed.PSObject.Properties['TailscaleIPs']) {
            foreach ($ip in @($parsed.TailscaleIPs)) {
                if (([string]$ip) -notmatch ':') {
                    $info.SelfIpv4 = [string]$ip
                    break
                }
            }
        }
        if ($null -ne $parsed.PSObject.Properties['Peer']) {
            $peerMap = $parsed.Peer
            if ($null -ne $peerMap) {
                foreach ($prop in $peerMap.PSObject.Properties) {
                    $peer = $prop.Value
                    if ($null -eq $peer) { continue }
                    $online = $false
                    if ($null -ne $peer.PSObject.Properties['Online']) {
                        $online = [bool]$peer.Online
                    }
                    if (-not $online) { continue }
                    $info.OnlinePeers = $info.OnlinePeers + 1
                    $curAddr = ''
                    $relay = ''
                    if ($null -ne $peer.PSObject.Properties['CurAddr']) { $curAddr = [string]$peer.CurAddr }
                    if ($null -ne $peer.PSObject.Properties['Relay']) { $relay = [string]$peer.Relay }
                    if ($curAddr) {
                        $info.DirectPeers = $info.DirectPeers + 1
                    }
                    elseif ($relay) {
                        $info.RelayPeers = $info.RelayPeers + 1
                    }
                }
            }
        }
        $info.Detail = ('backend={0}; onlinePeers={1}; direct={2}; relay={3}' -f $backend, $info.OnlinePeers, $info.DirectPeers, $info.RelayPeers)
    }
    catch {
        $info.Detail = ('status JSON parse failed: {0}' -f $_.Exception.Message)
    }
    return $info
}

function Get-TailscaleDnsInfo {
    param([string] $ExePath)
    $info = [pscustomobject]@{
        Checked = $false
        Enabled = $false
        MagicDnsEnabled = $false
        TailnetSuffix = ''
        Resolvers = @()
        MissingRequiredResolvers = @()
        Detail = ''
    }
    if (-not $ExePath) {
        $info.Detail = 'Tailscale CLI not found.'
        return $info
    }
    $run = Invoke-ReadOnlyTool -FilePath $ExePath -Arguments @('dns', 'status')
    $info.Checked = $true
    if ($run.ExitCode -ne 0) {
        $info.Detail = ($run.Lines -join ' ').Trim()
        return $info
    }
    $text = ($run.Lines -join "`n")
    $info.Enabled = ($text -match 'Tailscale DNS:\s*enabled')
    $info.MagicDnsEnabled = ($text -match 'MagicDNS:\s*enabled')
    $suffixMatch = [regex]::Match($text, 'suffix\s*=\s*([^\s\)]+)')
    if ($suffixMatch.Success) {
        $info.TailnetSuffix = $suffixMatch.Groups[1].Value.Trim()
    }
    $resolvers = @()
    $inResolverBlock = $false
    foreach ($line in $run.Lines) {
        $trimmed = $line.Trim()
        if ($trimmed -match '^Resolvers \(in preference order\)') {
            $inResolverBlock = $true
            continue
        }
        if ($inResolverBlock) {
            if (-not $trimmed) { break }
            $match = [regex]::Match($trimmed, '^-\s*([0-9a-fA-F:.]+)$')
            if ($match.Success) {
                $resolvers += $match.Groups[1].Value
            }
        }
    }
    $info.Resolvers = @($resolvers)
    $missing = @()
    foreach ($required in $requiredResolvers) {
        if ($resolvers -notcontains $required) {
            $missing += $required
        }
    }
    $info.MissingRequiredResolvers = @($missing)
    $info.Detail = ('enabled={0}; magicDns={1}; resolvers={2}' -f $info.Enabled, $info.MagicDnsEnabled, ($resolvers -join ','))
    return $info
}

function Get-TailscaleServeInfo {
    param([string] $ExePath)
    $info = [pscustomobject]@{
        Checked = $false
        Targets = @()
        Detail = ''
    }
    if (-not $ExePath) {
        $info.Detail = 'Tailscale CLI not found.'
        return $info
    }
    $run = Invoke-ReadOnlyTool -FilePath $ExePath -Arguments @('serve', 'status')
    $info.Checked = $true
    if ($run.ExitCode -ne 0) {
        $info.Detail = ($run.Lines -join ' ').Trim()
        return $info
    }
    $targets = @()
    $seenPublic = @{}
    $currentPublic = ''
    foreach ($line in $run.Lines) {
        if ($line -match '\|-->\s*tcp://[^:]+:(\d+)') {
            $targetPort = $Matches[1]
            if ($currentPublic -and -not $seenPublic.ContainsKey($currentPublic)) {
                $targets += ('{0}->{1}' -f $currentPublic, $targetPort)
                $seenPublic[$currentPublic] = $true
            }
            continue
        }
        if ($line -match '\|--\s*tcp://\S+:(\d+)') {
            $currentPublic = $Matches[1]
        }
    }
    $info.Targets = @($targets)
    $info.Detail = ('entries={0}' -f $targets.Count)
    return $info
}

function Get-WindowsDnsInfo {
    $info = [pscustomobject]@{
        Checked = $false
        TailscaleAdapterDns = @()
        AdapterDnsOk = $false
        NrptRuleOk = $false
        TailscaleMetric = 0
        OtherMinMetric = 0
        MetricOrderOk = $false
        Detail = ''
    }
    try {
        $adapters = @(Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction Stop | Where-Object { $_.InterfaceAlias -like '*Tailscale*' })
        $servers = @()
        foreach ($adapter in $adapters) {
            foreach ($server in @($adapter.ServerAddresses)) {
                $servers += [string]$server
            }
        }
        $info.TailscaleAdapterDns = @($servers)
        $info.AdapterDnsOk = ($servers -contains $tailscaleDnsIp)
        $info.Checked = $true
    }
    catch {
        $info.Detail = ('adapter DNS read failed: {0}' -f $_.Exception.Message)
    }
    try {
        $rules = @(Get-DnsClientNrptRule -ErrorAction Stop)
        foreach ($rule in $rules) {
            $namespaces = @()
            if ($null -ne $rule.PSObject.Properties['Namespace']) { $namespaces = @($rule.Namespace) }
            $nameServers = @()
            if ($null -ne $rule.PSObject.Properties['NameServers']) { $nameServers = @($rule.NameServers) }
            if (($namespaces -contains '.') -and ($nameServers -contains $tailscaleDnsIp)) {
                $info.NrptRuleOk = $true
            }
        }
    }
    catch {
        if (-not $info.Detail) {
            $info.Detail = ('NRPT read failed: {0}' -f $_.Exception.Message)
        }
    }
    try {
        $interfaces = @(Get-NetIPInterface -AddressFamily IPv4 -ErrorAction Stop | Where-Object { $_.ConnectionState -eq 'Connected' })
        $otherMetrics = @()
        foreach ($iface in $interfaces) {
            $alias = [string]$iface.InterfaceAlias
            $metric = [int]$iface.InterfaceMetric
            if ($alias -like '*Tailscale*') {
                if (($info.TailscaleMetric -eq 0) -or ($metric -lt $info.TailscaleMetric)) {
                    $info.TailscaleMetric = $metric
                }
            }
            elseif ($alias -notlike '*Loopback*') {
                $otherMetrics += $metric
            }
        }
        if ($otherMetrics.Count -gt 0) {
            $info.OtherMinMetric = ($otherMetrics | Measure-Object -Minimum).Minimum
        }
        if (($info.TailscaleMetric -gt 0) -and ($info.OtherMinMetric -gt 0)) {
            $info.MetricOrderOk = ($info.TailscaleMetric -lt $info.OtherMinMetric)
        }
    }
    catch {
        if (-not $info.Detail) {
            $info.Detail = ('interface metric read failed: {0}' -f $_.Exception.Message)
        }
    }
    return $info
}

function Get-ResolveChecks {
    $checks = @()
    foreach ($server in @($tailscaleDnsIp, '8.8.8.8', '1.1.1.1')) {
        $ok = $false
        $detail = ''
        try {
            $answers = @(Resolve-DnsName -Name 'google.com' -Server $server -Type A -DnsOnly -ErrorAction Stop | Where-Object { $_.PSObject.Properties['IPAddress'] })
            if ($answers.Count -gt 0) {
                $ok = $true
                $detail = ('answers={0}' -f $answers.Count)
            }
            else {
                $detail = 'no A answers'
            }
        }
        catch {
            $detail = $_.Exception.Message
        }
        $checks += [pscustomobject]@{
            Server = $server
            Name = 'google.com'
            Ok = $ok
            Detail = $detail
        }
    }
    return @($checks)
}

function Get-WslDnsInfo {
    param([string] $TailnetSuffix)
    $info = [pscustomobject]@{
        Checked = $false
        Present = $false
        Nameservers = @()
        SearchDomains = @()
        TailnetSuffixPresent = $false
        Detail = ''
    }
    $wslCommand = Get-Command -Name 'wsl.exe' -ErrorAction SilentlyContinue
    if ($null -eq $wslCommand) {
        $info.Detail = 'wsl.exe not found.'
        return $info
    }
    $info.Checked = $true
    $run = Invoke-ReadOnlyTool -FilePath ([string]$wslCommand.Source) -Arguments @('-e', 'cat', '/etc/resolv.conf')
    if ($run.ExitCode -ne 0) {
        $info.Detail = ($run.Lines -join ' ').Trim()
        return $info
    }
    $nameservers = @()
    $searchDomains = @()
    foreach ($line in $run.Lines) {
        $trimmed = $line.Trim()
        if ($trimmed -match '^nameserver\s+(\S+)') {
            $nameservers += $Matches[1]
        }
        elseif ($trimmed -match '^(search|domain)\s+(.+)$') {
            foreach ($token in ($Matches[2] -split '\s+')) {
                if ($token) { $searchDomains += $token }
            }
        }
    }
    $info.Nameservers = @($nameservers)
    $info.SearchDomains = @($searchDomains)
    $info.Present = ($nameservers.Count -gt 0)
    $suffixOk = $false
    foreach ($domain in $searchDomains) {
        if ($domain -like '*.ts.net') { $suffixOk = $true }
        if ($TailnetSuffix -and ($domain -eq $TailnetSuffix)) { $suffixOk = $true }
    }
    $info.TailnetSuffixPresent = $suffixOk
    $info.Detail = ('nameservers={0}; search={1}' -f ($nameservers -join ','), ($searchDomains -join ','))
    return $info
}

function Test-TcpPort {
    param(
        [string] $TargetHost,
        [int] $Port,
        [int] $TimeoutMs = 1500
    )
    $client = New-Object System.Net.Sockets.TcpClient
    $reachable = $false
    $detail = ''
    try {
        $async = $client.BeginConnect($TargetHost, $Port, $null, $null)
        if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            $client.EndConnect($async)
            $reachable = $true
            $detail = 'connected'
        }
        else {
            $detail = 'timeout'
        }
    }
    catch {
        $detail = $_.Exception.Message
    }
    finally {
        $client.Close()
    }
    return [pscustomobject]@{
        Reachable = $reachable
        Detail = $detail
    }
}

$findings = @()
function Add-Finding {
    param(
        [string] $Level,
        [string] $Area,
        [string] $Message,
        [string] $Action
    )
    $script:findings += [pscustomobject]@{
        Level = $Level
        Area = $Area
        Message = $Message
        Action = $Action
    }
}

$exePath = Find-TailscaleExe -RequestedPath $TailscaleExe
$statusInfo = Get-TailscaleStatusInfo -ExePath $exePath
$dnsInfo = Get-TailscaleDnsInfo -ExePath $exePath
$serveInfo = Get-TailscaleServeInfo -ExePath $exePath
$windowsDns = Get-WindowsDnsInfo

$resolveChecks = @()
if ($SkipResolve) {
    Add-Finding -Level 'INFO' -Area 'Resolve' -Message 'DNS resolution checks skipped (-SkipResolve).' -Action 'Run without -SkipResolve to verify 100.100.100.100, 8.8.8.8, and 1.1.1.1.'
}
else {
    $resolveChecks = Get-ResolveChecks
}

$wslDns = [pscustomobject]@{
    Checked = $false
    Present = $false
    Nameservers = @()
    SearchDomains = @()
    TailnetSuffixPresent = $false
    Detail = 'skipped'
}
if ($SkipWsl) {
    Add-Finding -Level 'INFO' -Area 'WslDns' -Message 'WSL resolv.conf check skipped (-SkipWsl).' -Action 'Run without -SkipWsl on a machine with WSL.'
}
else {
    $wslDns = Get-WslDnsInfo -TailnetSuffix $dnsInfo.TailnetSuffix
}

$orcaProbe = [pscustomobject]@{
    Checked = $false
    Host = $ProbeHost
    Port = $OrcaPort
    Reachable = $false
    Detail = 'not requested'
}
if ($ProbeHost -and ($OrcaPort -gt 0)) {
    $probeResult = Test-TcpPort -TargetHost $ProbeHost -Port $OrcaPort
    $orcaProbe.Checked = $true
    $orcaProbe.Reachable = $probeResult.Reachable
    $orcaProbe.Detail = $probeResult.Detail
}

if (-not $statusInfo.Present) {
    Add-Finding -Level 'WARN' -Area 'Tailscale' -Message 'Tailscale CLI was not found; tier-1 tailnet path is unverified.' -Action 'Install Tailscale from the official source after approval, sign in, then rerun this check.'
}
elseif (-not $statusInfo.Running) {
    Add-Finding -Level 'FAIL' -Area 'Tailscale' -Message ('Tailscale is not running ({0}).' -f $statusInfo.Detail) -Action 'Open Tailscale on this device and sign in; do not change firewall or router ports.'
}
else {
    Add-Finding -Level 'OK' -Area 'Tailscale' -Message ('Tailscale is running; {0}' -f $statusInfo.Detail) -Action 'No action.'
    if ($statusInfo.OnlinePeers -eq 0) {
        Add-Finding -Level 'WARN' -Area 'TailscalePeers' -Message 'No online Tailscale peers were reported.' -Action 'Confirm the other devices are on the same tailnet and online.'
    }
    if ($statusInfo.RelayPeers -gt 0) {
        Add-Finding -Level 'WARN' -Area 'TailscalePeers' -Message ('{0} online peer(s) use relay (DERP) instead of a direct path.' -f $statusInfo.RelayPeers) -Action 'Direct path is preferred; if it stays relayed, keep tier-2 Orca Relay as backup and check NAT/firewall policy without exposing ports.'
    }
    if ($statusInfo.DirectPeers -gt 0) {
        Add-Finding -Level 'OK' -Area 'TailscalePeers' -Message ('{0} online peer(s) have a direct Tailscale path.' -f $statusInfo.DirectPeers) -Action 'No action.'
    }
}

if ($serveInfo.Checked) {
    if ($serveInfo.Targets.Count -gt 0) {
        Add-Finding -Level 'OK' -Area 'TailscaleServe' -Message ('Tailscale serve targets: {0}' -f ($serveInfo.Targets -join ', ')) -Action 'If the Orca runtime port changes after reboot, retarget serve only after approval and record the previous target.'
    }
    else {
        Add-Finding -Level 'INFO' -Area 'TailscaleServe' -Message 'No Tailscale serve TCP entries were found (or none are configured).' -Action 'If laptops connect through a served port, verify with tailscale serve status on the host; do not open router ports.'
    }
}

if ($dnsInfo.Checked) {
    if (-not $dnsInfo.Enabled) {
        Add-Finding -Level 'FAIL' -Area 'TailscaleDns' -Message 'Tailscale DNS is not enabled on this device.' -Action 'After approval, enable Tailscale DNS in the Tailscale app (accept-dns). See docs/TAILSCALE_DNS.md.'
    }
    elseif (-not $dnsInfo.MagicDnsEnabled) {
        Add-Finding -Level 'WARN' -Area 'TailscaleDns' -Message 'Tailscale DNS is enabled but MagicDNS is not reported as enabled.' -Action 'Check MagicDNS in the Tailscale admin console after approval. See docs/TAILSCALE_DNS.md.'
    }
    else {
        Add-Finding -Level 'OK' -Area 'TailscaleDns' -Message ('Tailscale DNS and MagicDNS are enabled; suffix={0}' -f $dnsInfo.TailnetSuffix) -Action 'No action.'
    }
    if ($dnsInfo.MissingRequiredResolvers.Count -gt 0) {
        Add-Finding -Level 'WARN' -Area 'TailscaleResolvers' -Message ('Missing global resolvers: {0}' -f ($dnsInfo.MissingRequiredResolvers -join ', ')) -Action 'Add 8.8.8.8, 8.8.4.4, 1.1.1.1, 1.0.0.1 and enable Override DNS servers in the admin console after approval. See docs/TAILSCALE_DNS.md.'
    }
    else {
        Add-Finding -Level 'OK' -Area 'TailscaleResolvers' -Message 'Required global resolvers 8.8.8.8, 8.8.4.4, 1.1.1.1, 1.0.0.1 are present.' -Action 'No action.'
    }
}

if ($windowsDns.Checked) {
    if ($windowsDns.AdapterDnsOk) {
        Add-Finding -Level 'OK' -Area 'AdapterDns' -Message ('Tailscale adapter DNS includes {0}.' -f $tailscaleDnsIp) -Action 'No action.'
    }
    else {
        Add-Finding -Level 'WARN' -Area 'AdapterDns' -Message ('Tailscale adapter DNS does not include {0}.' -f $tailscaleDnsIp) -Action 'Verify Tailscale DNS is enabled on the device; do not edit adapter DNS manually unless approved. See docs/TAILSCALE_DNS.md.'
    }
}
else {
    Add-Finding -Level 'WARN' -Area 'AdapterDns' -Message ('Windows adapter DNS could not be read: {0}' -f $windowsDns.Detail) -Action 'Run this check in an elevated or normal user PowerShell 5.1 session on Windows.'
}

if ($windowsDns.NrptRuleOk) {
    Add-Finding -Level 'OK' -Area 'Nrpt' -Message ('NRPT rule "." points to {0}.' -f $tailscaleDnsIp) -Action 'No action.'
}
else {
    Add-Finding -Level 'WARN' -Area 'Nrpt' -Message ('NRPT rule "." -> {0} was not found.' -f $tailscaleDnsIp) -Action 'Confirm Tailscale DNS is enabled; do not add NRPT rules manually unless approved. See docs/TAILSCALE_DNS.md.'
}

if ($windowsDns.MetricOrderOk) {
    Add-Finding -Level 'OK' -Area 'InterfaceMetric' -Message ('Tailscale metric {0} is lower than other interface metric {1}.' -f $windowsDns.TailscaleMetric, $windowsDns.OtherMinMetric) -Action 'No action.'
}
elseif ($windowsDns.Checked) {
    Add-Finding -Level 'WARN' -Area 'InterfaceMetric' -Message ('Interface metric order not confirmed (Tailscale={0}, otherMin={1}).' -f $windowsDns.TailscaleMetric, $windowsDns.OtherMinMetric) -Action 'Inspect Get-NetIPInterface -AddressFamily IPv4; change metrics only after approval and record the old values.'
}

if (-not $SkipResolve) {
    foreach ($check in $resolveChecks) {
        if ($check.Ok) {
            Add-Finding -Level 'OK' -Area 'Resolve' -Message ('Resolve-DnsName google.com via {0}: {1}' -f $check.Server, $check.Detail) -Action 'No action.'
        }
        else {
            Add-Finding -Level 'WARN' -Area 'Resolve' -Message ('Resolve-DnsName google.com via {0} failed: {1}' -f $check.Server, $check.Detail) -Action 'Check Tailscale DNS/resolvers and internet connectivity. Do not change DNS settings without approval.'
        }
    }
}

if (-not $SkipWsl) {
    if (-not $wslDns.Checked) {
        Add-Finding -Level 'INFO' -Area 'WslDns' -Message ('WSL resolv.conf check not available: {0}' -f $wslDns.Detail) -Action 'Skip on machines without WSL; on WSL check /etc/resolv.conf and ip route manually.'
    }
    elseif (-not $wslDns.Present) {
        Add-Finding -Level 'WARN' -Area 'WslDns' -Message 'WSL /etc/resolv.conf has no nameserver entry.' -Action 'Restart WSL or check WSL DNS settings after approval; do not overwrite /etc/resolv.conf manually unless approved.'
    }
    elseif (-not $wslDns.TailnetSuffixPresent) {
        Add-Finding -Level 'WARN' -Area 'WslDns' -Message ('WSL resolv.conf has nameserver(s) {0} but no tailnet search suffix.' -f ($wslDns.Nameservers -join ',')) -Action 'Confirm Tailscale MagicDNS and WSL networking; see docs/TAILSCALE_DNS.md.'
    }
    else {
        Add-Finding -Level 'OK' -Area 'WslDns' -Message ('WSL resolv.conf nameserver(s)={0}; tailnet suffix present.' -f ($wslDns.Nameservers -join ',')) -Action 'No action.'
    }
}

if ($orcaProbe.Checked) {
    if ($orcaProbe.Reachable) {
        Add-Finding -Level 'OK' -Area 'OrcaPort' -Message ('TCP {0}:{1} is reachable.' -f $orcaProbe.Host, $orcaProbe.Port) -Action 'No action.'
    }
    else {
        Add-Finding -Level 'WARN' -Area 'OrcaPort' -Message ('TCP {0}:{1} is not reachable ({2}).' -f $orcaProbe.Host, $orcaProbe.Port, $orcaProbe.Detail) -Action 'Verify the host Orca is running, the port is current, and Tailscale serve targets the current runtime port. Use tier-2 Orca Relay if the direct path is down.'
    }
}

$result = [pscustomobject]@{
    CollectedAtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz')
    ReadOnly = $true
    OutputFileCreated = $false
    SystemChanges = $false
    TailscaleExeFound = [bool]$statusInfo.Present
    TailscaleRunning = [bool]$statusInfo.Running
    TailscaleSelfIpv4 = [string]$statusInfo.SelfIpv4
    TailscalePeers = [pscustomobject]@{
        Online = [int]$statusInfo.OnlinePeers
        Direct = [int]$statusInfo.DirectPeers
        Relay = [int]$statusInfo.RelayPeers
    }
    TailscaleDns = $dnsInfo
    TailscaleServe = $serveInfo
    WindowsDns = $windowsDns
    ResolveChecks = @($resolveChecks)
    ResolveSkipped = [bool]$SkipResolve
    WslDns = $wslDns
    OrcaProbe = $orcaProbe
    Findings = @($findings)
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 6
}
else {
    Write-Output 'Read-only network and Tailscale preflight result'
    Write-Output ('Collected: {0}' -f $result.CollectedAtLocal)
    Write-Output ('Tailscale CLI found: {0}' -f $result.TailscaleExeFound)
    Write-Output ('Tailscale running: {0}' -f $result.TailscaleRunning)
    Write-Output ('Tailscale DNS enabled: {0}; MagicDNS: {1}; suffix: {2}' -f $dnsInfo.Enabled, $dnsInfo.MagicDnsEnabled, $dnsInfo.TailnetSuffix)
    Write-Output ('Tailscale resolvers: {0}' -f ($dnsInfo.Resolvers -join ', '))
    Write-Output ('Tailscale serve targets: {0}' -f ($serveInfo.Targets -join ', '))
    Write-Output ('Windows adapter DNS: {0}' -f ($windowsDns.TailscaleAdapterDns -join ', '))
    Write-Output ('Windows NRPT rule ok: {0}' -f $windowsDns.NrptRuleOk)
    Write-Output ('Interface metric order ok: {0} (Tailscale={1}, otherMin={2})' -f $windowsDns.MetricOrderOk, $windowsDns.TailscaleMetric, $windowsDns.OtherMinMetric)
    if ($SkipResolve) {
        Write-Output 'Resolve checks: skipped'
    }
    else {
        foreach ($check in $resolveChecks) {
            Write-Output ('Resolve via {0}: ok={1} ({2})' -f $check.Server, $check.Ok, $check.Detail)
        }
    }
    if ($SkipWsl) {
        Write-Output 'WSL resolv.conf: skipped'
    }
    else {
        Write-Output ('WSL resolv.conf: nameservers={0}; search={1}' -f ($wslDns.Nameservers -join ', '), ($wslDns.SearchDomains -join ', '))
    }
    if ($orcaProbe.Checked) {
        Write-Output ('Orca port {0}:{1} reachable: {2}' -f $orcaProbe.Host, $orcaProbe.Port, $orcaProbe.Reachable)
    }
    Write-Output 'Findings:'
    foreach ($finding in $findings) {
        Write-Output ('[{0}] {1}: {2}' -f $finding.Level, $finding.Area, $finding.Message)
        if ($finding.Action -and ($finding.Action -ne 'No action.')) {
            Write-Output ('  next: {0}' -f $finding.Action)
        }
    }
    Write-Output 'Read only: yes'
    Write-Output 'Output file created: no'
    Write-Output 'System changes: no'
}

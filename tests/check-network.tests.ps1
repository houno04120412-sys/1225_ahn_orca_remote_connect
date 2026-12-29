$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$scriptPath = Join-Path $repoRoot 'scripts/check-network.ps1'
$inspectPath = Join-Path $repoRoot 'scripts/inspect.ps1'
$workflowPath = Join-Path $repoRoot 'scripts/workflow.ps1'

# 1. Parse every PowerShell script with the current (Windows PowerShell 5.1) parser.
foreach ($path in @($scriptPath, $inspectPath, $workflowPath)) {
    $tokens = $null
    $parseErrors = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors -and $parseErrors.Count -gt 0) {
        $messages = @($parseErrors | ForEach-Object { $_.Message }) -join '; '
        throw "PowerShell parse error in $path : $messages"
    }
}

# 2. JSON mode must return the read-only result structure without environment-specific assumptions.
$jsonRaw = @(& $scriptPath -SkipResolve -SkipWsl -AsJson)
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw "check-network.ps1 -AsJson failed with exit code $LASTEXITCODE" }
$result = ($jsonRaw -join "`n") | ConvertFrom-Json

$required = @(
    'CollectedAtLocal', 'ReadOnly', 'OutputFileCreated', 'SystemChanges',
    'TailscaleExeFound', 'TailscaleRunning', 'TailscalePeers',
    'TailscaleDns', 'TailscaleServe', 'WindowsDns', 'ResolveChecks',
    'ResolveSkipped', 'WslDns', 'OrcaProbe', 'Findings'
)
foreach ($name in $required) {
    if ($null -eq $result.PSObject.Properties[$name]) { throw "Missing check-network result field: $name" }
}
if ($result.ReadOnly -ne $true) { throw 'check-network ReadOnly must be true.' }
if ($result.OutputFileCreated -ne $false) { throw 'check-network must not create an output file.' }
if ($result.SystemChanges -ne $false) { throw 'check-network must not change system settings.' }
if ($result.ResolveSkipped -ne $true) { throw 'SkipResolve must be reflected in the result.' }
if ($null -eq $result.TailscaleDns.PSObject.Properties['Resolvers']) { throw 'TailscaleDns.Resolvers field missing.' }
if ($null -eq $result.TailscaleServe.PSObject.Properties['Targets']) { throw 'TailscaleServe.Targets field missing.' }
if ($null -eq $result.WindowsDns.PSObject.Properties['NrptRuleOk']) { throw 'WindowsDns.NrptRuleOk field missing.' }
if ($null -eq $result.WindowsDns.PSObject.Properties['MetricOrderOk']) { throw 'WindowsDns.MetricOrderOk field missing.' }
if ($null -eq $result.WslDns.PSObject.Properties['TailnetSuffixPresent']) { throw 'WslDns.TailnetSuffixPresent field missing.' }
if ($null -eq $result.OrcaProbe.PSObject.Properties['Checked']) { throw 'OrcaProbe.Checked field missing.' }

$findings = @($result.Findings)
if ($findings.Count -eq 0) { throw 'Findings must contain at least the skipped-check note.' }
foreach ($finding in $findings) {
    foreach ($field in @('Level', 'Area', 'Message', 'Action')) {
        if ($null -eq $finding.PSObject.Properties[$field]) { throw "Finding missing field: $field" }
    }
    if (@('OK', 'WARN', 'FAIL', 'INFO') -notcontains [string]$finding.Level) {
        throw "Unexpected finding level: $($finding.Level)"
    }
}

# 3. Text mode must print the read-only boundary lines and findings.
$text = (@(& $scriptPath -SkipResolve -SkipWsl) -join "`n")
foreach ($item in @('Read-only network and Tailscale preflight result', 'Findings:', 'Read only: yes', 'Output file created: no', 'System changes: no')) {
    if (-not $text.Contains($item)) { throw "Text output missing expected line: $item" }
}

# 4. Static guard: the read-only check scripts must not contain mutating commands.
$networkText = Get-Content -LiteralPath $scriptPath -Raw
$inspectText = Get-Content -LiteralPath $inspectPath -Raw
$forbidden = @(
    'Set-DnsClientServerAddress', 'Add-DnsClientNrptRule', 'Set-DnsClientNrptRule',
    'Remove-DnsClientNrptRule', 'New-NetFirewallRule', 'Set-NetFirewallProfile',
    'Set-NetIPInterface', 'tailscale set', 'tailscale up', 'tailscale down',
    'tailscale logout', 'serve --bg', 'Out-File', 'Set-Content', 'Add-Content',
    'New-Item', 'Remove-Item', 'Start-Process', 'Stop-Service', 'Restart-Service'
)
foreach ($pattern in $forbidden) {
    if ($networkText.Contains($pattern)) { throw "Forbidden mutating pattern in check-network.ps1: $pattern" }
    if ($inspectText.Contains($pattern)) { throw "Forbidden mutating pattern in inspect.ps1: $pattern" }
}

Write-Output 'PASS: check-network.ps1 parses in PowerShell 5.1, reports read-only findings, and contains no mutating commands.'

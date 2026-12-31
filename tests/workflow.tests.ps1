$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/workflow.ps1'
$output = @(& $scriptPath -DryRun)
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw "workflow.ps1 failed with exit code $LASTEXITCODE" }
$text = $output -join "`n"

$expected = @(
    'Desktop: read-only baseline check',
    'Desktop: user installs Orca',
    'Linux laptop: user connects it to the internet',
    'Linux laptop: user installs Orca',
    'Windows desktop + Linux laptop: test session',
    'copyable KakaoTalk message',
    'install Orca on Android',
    'Mobile: pair Orca',
    'Laptop has no internet',
    'Orca is unsupported on any one device',
    'User declines an optimization',
    'Pairing or reconnect fails',
    'Official Android link or UI is unverified',
    'No remote laptop/mobile is registered',
    'check-network.ps1',
    'check-network-linux.sh',
    'Tailscale DNS',
    'tailnet',
    'Tailscale serve',
    'tier-2',
    'Mobile is paired to the WSL host',
    'USB tethering',
    'USB debugging',
    'mobile control connection (ADB)',
    'adb tcpip 5555',
    'adb shell echo ok',
    'never delete documents, photos, videos, downloads, or app data',
    'Android USB tethering does not provide desktop internet',
    'Android USB debugging is not authorized',
    'Android rebooted without USB or trusted Wi-Fi',
    'app cache trim',
    'All connection alternatives fail',
    'Connection alternatives (try in order)',
    '1st/primary',
    '2nd/backup',
    '3rd/emergency',
    'Keep-alive (user setting style)',
    'Boot Keeper',
    'always-on VPN'
)
foreach ($item in $expected) {
    if (-not $text.Contains($item)) { throw "Dry-run is missing expected step: $item" }
}
if (-not $text.StartsWith('DRY RUN ONLY:')) { throw 'Dry-run must clearly state that it performs no changes.' }

# Mobile stages must be complete and in order.
$stepLines = @($output | Where-Object { $_ -match '^[0-9]+\. ' })
if ($stepLines.Count -ne 15) { throw "Dry-run must list 15 steps, got $($stepLines.Count)." }
$i13 = $text.IndexOf('13. Android mobile')
$i14 = $text.IndexOf('14. Android mobile')
$i15 = $text.IndexOf('15. Android mobile')
if ($i13 -lt 0 -or $i14 -le $i13 -or $i15 -le $i14) { throw 'Android mobile steps 13-15 are missing or out of order.' }

# Static guard: the dry-run script itself must not contain destructive or mutating commands.
$workflowText = Get-Content -LiteralPath $scriptPath -Raw
$forbidden = @('Remove-Item', 'Set-Content', 'Out-File', 'pm clear', 'adb shell rm', 'adb uninstall', 'Format-Volume', 'Clear-Disk')
foreach ($pattern in $forbidden) {
    if ($workflowText.Contains($pattern)) { throw "Forbidden destructive pattern in workflow.ps1: $pattern" }
}

# Mobile runbook and example config must keep the non-destructive contract.
$repoRoot = Split-Path -Parent $PSScriptRoot
$mobileDoc = Join-Path $repoRoot 'docs/MOBILE_ANDROID.md'
if (-not (Test-Path -LiteralPath $mobileDoc)) { throw 'docs/MOBILE_ANDROID.md is missing.' }
$mobileText = Get-Content -LiteralPath $mobileDoc -Raw -Encoding UTF8
foreach ($needle in @('adb tcpip 5555', 'adb shell echo ok', 'pm trim-caches', 'USB')) {
    if (-not $mobileText.Contains($needle)) { throw "Mobile runbook is missing: $needle" }
}
$devicePath = Join-Path $repoRoot 'docs/device.example.json'
$device = (Get-Content -LiteralPath $devicePath -Raw -Encoding UTF8) | ConvertFrom-Json
if ($device.mobile.tethering -ne 'usb') { throw 'device.example.json mobile.tethering must be usb.' }
if (($device.mobile.controlOrder -join ',') -ne 'tailscale,lan,usb') { throw 'device.example.json mobile.controlOrder must be tailscale,lan,usb.' }
if ($device.mobile.optimization.deleteUserData -ne $false) { throw 'device.example.json mobile.optimization.deleteUserData must be false.' }
if ($device.mobile.keepAlive.alwaysOnVpn -ne 'tailscale') { throw 'device.example.json mobile.keepAlive.alwaysOnVpn must be tailscale.' }
if ($device.mobile.keepAlive.vpnLockdown -ne $false) { throw 'device.example.json mobile.keepAlive.vpnLockdown must be false.' }
if ($device.mobile.keepAlive.batterySaver -ne 'off') { throw 'device.example.json mobile.keepAlive.batterySaver must be off.' }
if ($device.mobile.keepAlive.privateDns -ne 'keep') { throw 'device.example.json mobile.keepAlive.privateDns must be keep.' }

Write-Output 'PASS: dry-run includes the desktop-first three-device sequence, the ordered Android mobile stages, non-destructive guards, connection alternatives, and states that it performs no changes.'

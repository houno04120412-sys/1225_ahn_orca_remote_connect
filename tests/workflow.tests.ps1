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
    'app cache trim'
)
foreach ($item in $expected) {
    if (-not $text.Contains($item)) { throw "Dry-run is missing expected step: $item" }
}
if (-not $text.StartsWith('DRY RUN ONLY:')) { throw 'Dry-run must clearly state that it performs no changes.' }

Write-Output 'PASS: dry-run includes the desktop-first three-device sequence and states that it performs no changes.'

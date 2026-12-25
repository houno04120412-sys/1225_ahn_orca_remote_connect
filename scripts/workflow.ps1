[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [switch] $DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

if (-not $DryRun) {
    throw 'This workflow currently supports dry-run only. No device changes are implemented.'
}

$steps = @(
    '1. Desktop: read-only baseline check; report safe optimization candidates.',
    '2. Desktop: user reviews and approves each change; apply and measure one at a time.',
    '3. Desktop: user installs Orca from the verified official source; prepare host and test locally.',
    '4. Linux laptop: user connects it to the internet; run the Bash read-only baseline check.',
    '5. Linux laptop: review and approve each safe optimization; apply and measure one at a time.',
    '6. Linux laptop: user installs Orca from the verified official AppImage/source and connects to desktop host.',
    '7. Windows desktop + Linux laptop: test session, disconnect, reconnect, and confirm work stays on desktop.',
    '8. Desktop chat: prepare one copyable KakaoTalk message with the verified Android link and steps.',
    '9. User: manually send that message in KakaoTalk and install Orca on Android.',
    '10. Mobile: pair Orca with the same desktop work environment and verify a test session.'
)

Write-Output 'DRY RUN ONLY: no installation, optimization, cleanup, network, or configuration action was performed.'
foreach ($step in $steps) {
    Write-Output $step
}

Write-Output 'Potential blockers to resolve during the real run:'
Write-Output '- Confirm the Linux Orca build and the exact SSH target/Remote Orca Server path supported by the Windows desktop version.'
Write-Output '- Pairing may require same-network access, an approved VPN, or an owner action in the desktop UI.'
Write-Output '- Low disk space or high background load may require a separately approved change; this workflow will not delete files or disable apps.'
Write-Output '- Sleep, firewall policy, or organization policy may block reconnection; do not bypass policy or expose router ports.'

Write-Output 'Simulated exception paths:'
Write-Output '- Laptop has no internet: pause at step 4; user reconnects it to an approved network, then reruns the read-only check.'
Write-Output '- Orca is unsupported on any one device: stop before installing that device; verify official support or report the blocker.'
Write-Output '- User declines an optimization: skip that change; continue only if the remaining system meets the next-stage requirements.'
Write-Output '- Pairing or reconnect fails: stop the test, capture a redacted error, verify host/network/policy read-only, and do not open public ports.'
Write-Output '- Official Android link or UI is unverified: do not send a guessed link; hold mobile setup until verified.'
Write-Output '- No remote laptop/mobile is registered: mark only the local checks as tested; do not claim end-to-end validation.'

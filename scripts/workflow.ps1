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
    '2. Desktop: run read-only network/Tailscale check (check-network.ps1); user reviews and approves Tailscale install, sign-in, and DNS settings from docs/TAILSCALE_DNS.md; verify tier-1 tailnet path.',
    '3. Desktop: user reviews and approves each change; apply and measure one at a time.',
    '4. Desktop: user installs Orca from the verified official source; prepare host and test locally.',
    '5. Linux laptop: user connects it to the internet; run the Bash read-only baseline check.',
    '6. Linux laptop: run read-only network/Tailscale check (check-network-linux.sh); user approves Tailscale sign-in and connects the laptop to the same tailnet.',
    '7. Linux laptop: review and approve each safe optimization; apply and measure one at a time.',
    '8. Linux laptop: user installs Orca from the verified official AppImage/source and connects to the desktop host via tailnet address (orca pair --address <tailnet-host>); keep tier-2 relay as backup.',
    '9. Windows desktop + Linux laptop: test session, disconnect, reconnect, and confirm work stays on desktop; check Orca port and Tailscale serve target after reboot.',
    '10. Desktop chat: prepare one copyable KakaoTalk message with the verified Android link and steps.',
    '11. User: manually send that message in KakaoTalk and install Orca on Android.',
    '12. Mobile: pair Orca with the same desktop work environment (tailnet address first, Orca Relay as tier-2 backup) and verify a test session.',
    '13. Android mobile: connect the phone to the desktop with a USB data cable; user enables USB tethering and, if ADB is needed, USB debugging with the RSA prompt; verify desktop internet through the phone and keep the mobile connection working with Wi-Fi off.',
    '14. Android mobile: verify the mobile control connection (ADB) in order: 1) Tailscale <phone-tailnet-ip>:5555, 2) same Wi-Fi/LAN direct, 3) USB cable; restore the fixed port with adb tcpip 5555 after USB or a random TLS port, and check adb shell echo ok with only one ADB connection.',
    '15. Android mobile: read-only baseline (storage, photos/documents manifest hash, app cache, settings), then user approves each non-destructive optimization item; apply and compare; never delete documents, photos, videos, downloads, or app data.'
)

Write-Output 'DRY RUN ONLY: no installation, optimization, cleanup, network, or configuration action was performed.'
foreach ($step in $steps) {
    Write-Output $step
}

Write-Output 'Potential blockers to resolve during the real run:'
Write-Output '- Confirm the Linux Orca build and the exact SSH target/Remote Orca Server path supported by the Windows desktop version.'
Write-Output '- Tailscale may be missing, signed out, or show peers as relay (DERP) instead of direct; run check-network before pairing and keep tier-2 Orca Relay as backup.'
Write-Output '- Tailscale DNS mismatch (global resolvers, Override DNS, MagicDNS, adapter DNS, NRPT, interface metric) blocks MagicDNS names; apply only approved changes from docs/TAILSCALE_DNS.md.'
Write-Output '- Orca runtime port can change after reboot (for example 6801 to 6802); keep Tailscale serve pointed at the current port and verify with check-network.'
Write-Output '- Pairing may require same-network access, an approved VPN, or an owner action in the desktop UI.'
Write-Output '- Low disk space or high background load may require a separately approved change; this workflow will not delete files or disable apps.'
Write-Output '- Sleep, firewall policy, or organization policy may block reconnection; do not bypass policy or expose router ports.'

Write-Output 'Simulated exception paths:'
Write-Output '- Laptop has no internet: pause at step 5; user reconnects it to an approved network, then reruns the read-only check.'
Write-Output '- Orca is unsupported on any one device: stop before installing that device; verify official support or report the blocker.'
Write-Output '- User declines an optimization: skip that change; continue only if the remaining system meets the next-stage requirements.'
Write-Output '- Tailscale DNS is disabled or resolver/NRPT/metric checks fail: stay read-only, report the check-network finding, and apply only the approved fix in docs/TAILSCALE_DNS.md.'
Write-Output '- Tailnet path shows relay (DERP) or peer is idle/offline: verify both devices are online and on the same tailnet; if the direct path stays down, use tier-2 Orca Relay without opening router ports.'
Write-Output '- Orca port changed after reboot or Tailscale serve target is stale: verify the current port with check-network, retarget serve only after approval, and record the old target for rollback.'
Write-Output '- Pairing or reconnect fails: stop the test, capture a redacted error, verify host/network/policy read-only, and do not open public ports.'
Write-Output '- Mobile is paired to the WSL host instead of the Windows desktop host or account/usage stays loading: re-pair mobile to the desktop Orca host; do not reuse the desktop management pairing code.'
Write-Output '- Official Android link or UI is unverified: do not send a guessed link; hold mobile setup until verified.'
Write-Output '- Android USB tethering does not provide desktop internet or the cable is charge-only: stop at step 13; ask the user to enable USB tethering with a data cable; do not continue mobile control setup.'
Write-Output '- Android USB debugging is not authorized or the phone shows unauthorized/offline: ask the user to accept the USB debugging prompt; keep the paired PC key and retry the ADB routes in order.'
Write-Output '- Android rebooted without USB or trusted Wi-Fi: wireless debugging stays off on mobile data only; connect USB once for adb tcpip 5555 or enable wireless debugging on trusted Wi-Fi, and record the limitation.'
Write-Output '- User declines a mobile optimization item or asks to free more space by deleting data: skip the item; never delete documents, photos, videos, downloads, or app data; only apply approved non-destructive settings or app cache trim.'
Write-Output '- No remote laptop/mobile is registered: mark only the local checks as tested; do not claim end-to-end validation.'
Write-Output '- All connection alternatives fail: stop at the failing step, record the redacted error and limitation; do not delete data, reset apps, or open public ports.'

Write-Output 'Connection alternatives (try in order):'
Write-Output '- 1st/primary: Tailscale direct path (mobile Orca and laptop Orca via tailscale serve; mobile ADB <phone-tailnet-ip>:5555); mobile network Wi-Fi.'
Write-Output '- 2nd/backup: Orca Relay for Orca apps (host account sign-in required); same Wi-Fi/LAN direct for mobile ADB (last LAN IP, mDNS _adb._tcp/_adb-tls-connect._tcp, TLS port scan, /24 5555 scan); mobile network USB tethering.'
Write-Output '- 3rd/emergency: USB cable for mobile ADB (adb tcpip 5555); mobile network mobile data over Tailscale.'
Write-Output '- Keep-alive (user setting style): battery saver off, Tailscale always-on VPN (lockdown off), Doze/background/Data Saver exceptions for Tailscale, Orca, snippet app, Boot Keeper; private DNS unchanged; Boot Keeper re-enables adb_wifi_enabled after boot and every 15 minutes.'
Write-Output '- Before changing route, run the read-only health check (adb shell echo ok, tailscale ping, Orca test session); disconnect unresponsive TCP and try the next alternative; never delete documents, photos, or app data.'

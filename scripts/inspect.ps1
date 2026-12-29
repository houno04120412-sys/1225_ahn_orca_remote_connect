[CmdletBinding()]
param(
    [switch] $AsJson
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8
$OutputEncoding = $utf8

function Get-InspectionResult {
    # Read only system inventory. Do not inspect user profiles, documents, or apps.
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $computer = Get-CimInstance -ClassName Win32_ComputerSystem
    $systemDrive = [System.Environment]::GetEnvironmentVariable('SystemDrive')
    $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$systemDrive'"
    $battery = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
    $tailscalePresent = $false
    if ($null -ne (Get-Command -Name 'tailscale.exe' -ErrorAction SilentlyContinue)) {
        $tailscalePresent = $true
    }
    elseif ($env:ProgramFiles -and (Test-Path -LiteralPath (Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe'))) {
        $tailscalePresent = $true
    }

    [pscustomobject]@{
        WindowsCaption = [string]$os.Caption
        WindowsVersion = [string]$os.Version
        WindowsBuild = [string]$os.BuildNumber
        Architecture = [string]$os.OSArchitecture
        PowerShellVersion = [string]$PSVersionTable.PSVersion
        PhysicalMemoryGiB = [math]::Round(([double]$computer.TotalPhysicalMemory / 1GB), 1)
        SystemDrive = [string]$systemDrive
        SystemDriveFreeGiB = [math]::Round(([double]$disk.FreeSpace / 1GB), 1)
        BatteryPresent = ($battery.Count -gt 0)
        TailscalePresent = $tailscalePresent
        CollectedAtLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz')
        ReadOnly = $true
        OutputFileCreated = $false
        UserFilesInspected = $false
        AppsInspectedOrChanged = $false
    }
}

try {
    $result = Get-InspectionResult
    if ($AsJson) {
        $result | ConvertTo-Json -Depth 3
    }
    else {
        Write-Host 'Read-only Windows preflight result'
        $result | Format-List
        Write-Host 'System information only. No output file was created.'
    }
}
catch {
    Write-Error ("Inspection failed: {0}" -f $_.Exception.Message)
    exit 1
}

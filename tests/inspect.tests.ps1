$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/inspect.ps1'
$raw = & $scriptPath -AsJson
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw "inspect.ps1 failed with exit code $LASTEXITCODE" }
$result = $raw | ConvertFrom-Json

$required = @(
    'WindowsCaption', 'WindowsVersion', 'WindowsBuild', 'Architecture',
    'PowerShellVersion', 'PhysicalMemoryGiB', 'SystemDrive',
    'SystemDriveFreeGiB', 'BatteryPresent', 'TailscalePresent', 'ReadOnly',
    'OutputFileCreated', 'UserFilesInspected', 'AppsInspectedOrChanged'
)
foreach ($name in $required) {
    if ($null -eq $result.PSObject.Properties[$name]) { throw "Missing result field: $name" }
}
if ($result.ReadOnly -ne $true) { throw 'ReadOnly must be true.' }
if ($result.OutputFileCreated -ne $false) { throw 'The inspection must not create an output file.' }
if ($result.UserFilesInspected -ne $false) { throw 'The inspection must not inspect user files.' }
if ($result.AppsInspectedOrChanged -ne $false) { throw 'The inspection must not inspect or change apps.' }
if ($result.PhysicalMemoryGiB -le 0) { throw 'Physical memory must be a positive number.' }
if ($result.SystemDriveFreeGiB -lt 0) { throw 'System drive free space cannot be negative.' }

Write-Output 'PASS: inspect.ps1 returned required system fields and declared read-only boundaries.'

[CmdletBinding()]
param([switch]$Initialize)

$ErrorActionPreference = 'Stop'
$key = 'KEELMATRIX_NO_TELEMETRY'
$invalid = 'Validation requires KEELMATRIX_NO_TELEMETRY=1. Remove obsolete or misspelled telemetry settings.'

function Test-TelemetryNameVariant([string]$Name, [string]$Expected) {
    if ([Math]::Abs($Name.Length - $Expected.Length) -gt 1) { return $false }

    # The first difference must account for the entire edit, including at either end.
    $Name = $Name.ToUpperInvariant()
    $i = 0
    while ($i -lt $Name.Length -and $i -lt $Expected.Length -and $Name[$i] -ceq $Expected[$i]) { $i++ }

    if ($Name.Length -gt $Expected.Length) { return $Name.Remove($i, 1).Equals($Expected) }
    if ($Name.Length -lt $Expected.Length) { return $Expected.Remove($i, 1).Equals($Name) }
    if ($i -eq $Name.Length -or $Name.Substring($i + 1).Equals($Expected.Substring($i + 1))) { return $true }
    return $Name[$i] -ceq $Expected[$i + 1] -and $Name[$i + 1] -ceq $Expected[$i] -and
        $Name.Substring($i + 2).Equals($Expected.Substring($i + 2))
}

# Check the original names even when a parent already supplied the correct setting.
foreach ($name in [Environment]::GetEnvironmentVariables().Keys) {
    if ($key.Equals($name)) { continue }
    if ($name -like 'KEELMATRIX*TELEM*' -or
        (Test-TelemetryNameVariant $name $key) -or
        (Test-TelemetryNameVariant $name 'KEELMATRIX_TELEMETRY')) {
        throw $invalid
    }
}

# Only a direct local entry point may supply a missing default. Never repair
# a workflow or nested invocation after its environment has been merged.
if ($Initialize -and $env:GITHUB_ACTIONS -ne 'true' -and $env:CORSSPEC_VALIDATION -ne '1' -and $null -eq $env:KEELMATRIX_NO_TELEMETRY) {
    $env:KEELMATRIX_NO_TELEMETRY = '1'
}

if (-not '1'.Equals($env:KEELMATRIX_NO_TELEMETRY)) { throw $invalid }

if ($Initialize) {
    $env:CORSSPEC_VALIDATION = '1'
}

[CmdletBinding()]
param([switch]$Initialize)

$ErrorActionPreference = 'Stop'
$key = 'KEELMATRIX_NO_TELEMETRY'

# Only a direct local entry point may supply a missing default. Never repair
# a workflow or nested invocation after its environment has been merged.
if ($Initialize -and $env:GITHUB_ACTIONS -ne 'true' -and $env:CORSSPEC_VALIDATION -ne '1' -and $null -eq $env:KEELMATRIX_NO_TELEMETRY) {
    $env:KEELMATRIX_NO_TELEMETRY = '1'
}

$settings = @([Environment]::GetEnvironmentVariables().Keys | Where-Object { $_ -like 'KEELMATRIX*TELEM*' })
if ($settings.Count -ne 1 -or $settings[0] -cne $key -or $env:KEELMATRIX_NO_TELEMETRY -cne '1') {
    throw 'Validation requires KEELMATRIX_NO_TELEMETRY=1. Remove obsolete or misspelled telemetry settings.'
}

if ($Initialize) {
    $env:CORSSPEC_VALIDATION = '1'
}

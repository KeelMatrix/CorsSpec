[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ("corsspec-telemetry-" + [guid]::NewGuid().ToString('N'))
$scripts = Join-Path $fixture 'scripts'
$smoke = Join-Path $scripts 'Invoke-PackageSmoke.ps1'
$commands = [Collections.Generic.List[string]]::new()
$oldOptOut = $env:KEELMATRIX_NO_TELEMETRY
$oldLegacy = $env:KEELMATRIX_TELEMETRY
$oldValidation = $env:CORSSPEC_VALIDATION
$oldActions = $env:GITHUB_ACTIONS

# Observe child settings and command order without restoring or running a package.
function dotnet {
    if ($env:KEELMATRIX_NO_TELEMETRY -cne '1' -or $env:CORSSPEC_VALIDATION -cne '1') {
        throw 'Smoke launched an unguarded command.'
    }
    $commands.Add($args[0])
    if ($override) { $env:KEELMATRIX_NO_TELEMETRY = '0' }
    $global:LASTEXITCODE = if ($args[0] -eq 'run') { 47 } else { 0 }
}

function Assert-SmokeRejected {
    try { & $smoke -PackageDirectory $fixture }
    catch {
        if ($_.Exception.Message -like 'Validation requires KEELMATRIX_NO_TELEMETRY*') { return }
        throw
    }
    throw 'Smoke accepted invalid telemetry settings.'
}

try {
    New-Item -ItemType Directory -Path $scripts -Force | Out-Null
    foreach ($file in 'Invoke-PackageSmoke.ps1', 'Assert-ValidationTelemetry.ps1') {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $scripts
    }

    $env:CORSSPEC_VALIDATION = '1'
    foreach ($value in @($null, '', '0', 'true', '1 ')) {
        $env:KEELMATRIX_NO_TELEMETRY = $value
        Assert-SmokeRejected
    }
    $env:KEELMATRIX_NO_TELEMETRY = '1'
    $env:KEELMATRIX_TELEMETRY = 'off'
    Assert-SmokeRejected
    if ($commands.Count) { throw 'Invalid input reached restore.' }

    $env:KEELMATRIX_TELEMETRY = $null
    $env:KEELMATRIX_NO_TELEMETRY = $null
    $env:CORSSPEC_VALIDATION = $null
    $env:GITHUB_ACTIONS = $null
    $override = $true
    Assert-SmokeRejected
    if (($commands -join ',') -ne 'restore') { throw 'Override after restore reached the consumer.' }

    $override = $false
    $commands.Clear()
    & $smoke -PackageDirectory $fixture
    if ($LASTEXITCODE -ne 47 -or ($commands -join ',') -ne 'restore,run') { throw 'Smoke lost the consumer failure.' }
    if ($null -ne $env:KEELMATRIX_NO_TELEMETRY -or $null -ne $env:CORSSPEC_VALIDATION) { throw 'Smoke leaked child settings.' }
    Write-Output 'Validation telemetry and smoke failure propagation passed.'
}
finally {
    $env:KEELMATRIX_NO_TELEMETRY = $oldOptOut
    $env:KEELMATRIX_TELEMETRY = $oldLegacy
    $env:CORSSPEC_VALIDATION = $oldValidation
    $env:GITHUB_ACTIONS = $oldActions
    Remove-Item -LiteralPath $fixture -Recurse -Force -ErrorAction SilentlyContinue
}

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ("corsspec-telemetry-" + [guid]::NewGuid().ToString('N'))
$scripts = Join-Path $fixture 'scripts'
$smoke = Join-Path $scripts 'Invoke-PackageSmoke.ps1'
$validate = Join-Path $scripts 'Validate.ps1'
$commands = [Collections.Generic.List[string]]::new()
$oldOptOut = $env:KEELMATRIX_NO_TELEMETRY
$oldLegacy = $env:KEELMATRIX_TELEMETRY
$oldTypo = $env:KEELMATRIX_NO_TELMETRY
$oldUnrelated = $env:KEELMATRIX_NO_COLOR
$oldValidation = $env:CORSSPEC_VALIDATION
$oldActions = $env:GITHUB_ACTIONS

# Observe child settings and command order without restoring or running a package.
function dotnet {
    if ($env:KEELMATRIX_NO_TELEMETRY -cne '1' -or $env:CORSSPEC_VALIDATION -cne '1') {
        throw 'Smoke launched an unguarded command.'
    }
    $commands.Add($args[0])
    if ($override -eq 'value') { $env:KEELMATRIX_NO_TELEMETRY = '0' }
    if ($override -eq 'name') { $env:KEELMATRIX_NO_TELMETRY = '0' }
    $global:LASTEXITCODE = if ($args[0] -eq 'run') { 47 } else { 0 }
}

function Assert-SettingsRejected([scriptblock]$Command) {
    $key = $env:KEELMATRIX_NO_TELEMETRY
    $marker = $env:CORSSPEC_VALIDATION
    try { & $Command }
    catch {
        if ($_.Exception.Message -like 'Validation requires KEELMATRIX_NO_TELEMETRY*') { return }
        throw
    }
    finally {
        if ($key -cne $env:KEELMATRIX_NO_TELEMETRY -or $marker -cne $env:CORSSPEC_VALIDATION) {
            throw 'Rejected settings changed the caller environment.'
        }
    }
    throw 'Validation accepted invalid telemetry settings.'
}

try {
    New-Item -ItemType Directory -Path $scripts -Force | Out-Null
    foreach ($file in 'Invoke-PackageSmoke.ps1', 'Validate.ps1', 'Assert-ValidationTelemetry.ps1') {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $scripts
    }

    $runSmoke = { & $smoke -PackageDirectory $fixture }
    $env:CORSSPEC_VALIDATION = '1'
    foreach ($value in @($null, '', '0', 'true', '1 ')) {
        $env:KEELMATRIX_NO_TELEMETRY = $value
        Assert-SettingsRejected $runSmoke
    }
    $env:KEELMATRIX_NO_TELEMETRY = '1'
    $env:KEELMATRIX_TELEMETRY = 'off'
    Assert-SettingsRejected $runSmoke

    $env:KEELMATRIX_TELEMETRY = $null
    $env:KEELMATRIX_NO_TELMETRY = $null
    $env:CORSSPEC_VALIDATION = $null
    $env:GITHUB_ACTIONS = $null

    # Exercise local defaulting and an inherited opt-out. Include edits that break
    # the telemetry prefix as well as names still covered by the broader check.
    foreach ($name in @(
        'KEELMATRIX_NO_TELMETRY', 'KEELMATRIX_NO_TEELMETRY', 'KEELMATRIX_NO_TELEEMETRY', 'KEELMATRIX_NO_TELXMETRY',
        'KEELMATRIX_TELMETRY', 'KEELMATRIX_TEELMETRY', 'KEELMATRIX_TELEEMETRY', 'KEELMATRIX_TELXMETRY',
        'EELMATRIX_NO_TELEMETRY', 'KXELMATRIX_TELEMETRY', 'KEELMATRIX_NO_TELEMETRYY', 'KEELMATRIX_OTHER_TELEMETRY'
    )) {
        $saved = [Environment]::GetEnvironmentVariable($name)
        try {
            [Environment]::SetEnvironmentVariable($name, '0')
            foreach ($value in @($null, '1')) {
                $env:KEELMATRIX_NO_TELEMETRY = $value
                Assert-SettingsRejected { & $validate }
                Assert-SettingsRejected $runSmoke
            }
        }
        finally {
            if ($null -eq $saved) { Remove-Item -LiteralPath "Env:$name" }
            else { [Environment]::SetEnvironmentVariable($name, $saved) }
        }
    }
    if ($commands.Count) { throw 'Invalid input reached restore.' }

    $env:KEELMATRIX_NO_TELEMETRY = $null
    foreach ($override in 'value', 'name') {
        $commands.Clear()
        try { Assert-SettingsRejected $runSmoke }
        finally { $env:KEELMATRIX_NO_TELMETRY = $null }
        if (($commands -join ',') -ne 'restore') { throw 'Override after restore reached the consumer.' }
    }

    $override = $null
    $env:KEELMATRIX_NO_COLOR = '1'
    foreach ($value in @($null, '1')) {
        $env:KEELMATRIX_NO_TELEMETRY = $value
        $commands.Clear()
        & $smoke -PackageDirectory $fixture
        if ($LASTEXITCODE -ne 47 -or ($commands -join ',') -ne 'restore,run') { throw 'Smoke lost the consumer failure.' }
        if ($value -cne $env:KEELMATRIX_NO_TELEMETRY -or $null -ne $env:CORSSPEC_VALIDATION) { throw 'Smoke leaked child settings.' }
    }
    Write-Output 'Validation telemetry and smoke failure propagation passed.'
}
finally {
    $env:KEELMATRIX_NO_TELEMETRY = $oldOptOut
    $env:KEELMATRIX_TELEMETRY = $oldLegacy
    $env:KEELMATRIX_NO_TELMETRY = $oldTypo
    $env:KEELMATRIX_NO_COLOR = $oldUnrelated
    $env:CORSSPEC_VALIDATION = $oldValidation
    $env:GITHUB_ACTIONS = $oldActions
    Remove-Item -LiteralPath $fixture -Recurse -Force -ErrorAction SilentlyContinue
}

# Builds Hades and its sandbox helper on Windows, then opens Hades.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\run-app-windows.ps1 [DATA_FOLDER]
param([string]$DataFolder)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Set-Location (Join-Path $PSScriptRoot '..')

$blood = (Get-Command blood -ErrorAction SilentlyContinue).Source
if (!$blood) { throw 'blood 0.0.21 must be on PATH.' }
$clang = $env:BLOOD_CC
if (!$clang -or !(Test-Path $clang)) {
    $found = Get-Command clang -ErrorAction SilentlyContinue
    if (!$found) { throw 'clang is needed to build hades-sandbox.exe.' }
    $clang = $found.Source
}

$out = Join-Path $env:TEMP 'hades-app'
[IO.Directory]::CreateDirectory($out) | Out-Null
$exe = Join-Path $out 'hades.exe'
& $blood build hades.app.main.main --release -o $exe
if ($LASTEXITCODE -ne 0 -or !(Test-Path $exe)) { throw 'blood build failed' }
$helper = Join-Path $out 'hades-sandbox.exe'
& $clang -O2 -o $helper (Join-Path (Get-Location).Path 'pkg\engine\win\sandbox_helper.c') -luserenv -ladvapi32
if ($LASTEXITCODE -ne 0 -or !(Test-Path $helper)) { throw 'the Windows sandbox helper did not build' }

if ($DataFolder) { & $exe $DataFolder } else { & $exe }

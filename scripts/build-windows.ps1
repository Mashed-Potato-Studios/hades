# Builds Hades on Windows and makes its installer: build-windows.ps1 VERSION COMMIT DAY OUT
# Run it in a checkout made for this, because it writes the version into pkg\app\version.blood.
# Needs Blood 0.0.21, clang and NSIS (makensis.exe on PATH).
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$Commit,
    [Parameter(Mandatory = $true)][string]$Day,
    [Parameter(Mandatory = $true)][string]$Out
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

foreach ($given in @($Version, $Commit, $Day)) {
    if ($given -notmatch '^[0-9A-Za-z.-]+$') {
        throw "`"$given`" is not a version, commit or day"
    }
}
if ($Commit -notmatch '^[0-9a-f]{40}$') { throw 'The commit must be 40 lowercase hexadecimal characters.' }
if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw "No Windows build for $env:PROCESSOR_ARCHITECTURE." }

$root = (Get-Location).Path
$git = (Get-Command git -ErrorAction SilentlyContinue).Source
if (!$git) { throw 'git is needed to check the checkout.' }
$head = (& $git rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $head -ne $Commit) { throw "this checkout is not at $Commit" }

$blood = (Get-Command blood -ErrorAction SilentlyContinue).Source
if (!$blood) { throw 'blood 0.0.21 must be on PATH.' }
$clang = $env:BLOOD_CC
if (!$clang -or !(Test-Path $clang)) {
    $found = Get-Command clang -ErrorAction SilentlyContinue
    if (!$found) { throw 'clang is needed to build hades-sandbox.exe.' }
    $clang = $found.Source
}

$stage = Join-Path $Out 'hades'
$outFull = [IO.Path]::GetFullPath($Out)
if (!(Test-Path $outFull)) { [IO.Directory]::CreateDirectory($outFull) | Out-Null }
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
[IO.Directory]::CreateDirectory($stage) | Out-Null

$versionFile = Join-Path $root 'pkg\app\version.blood'
$original = [IO.File]::ReadAllText($versionFile)
try {
    $next = [regex]::Replace($original, '(?m)^pub const VERSION: str = .*$', "pub const VERSION: str = `"$Version`"")
    $next = [regex]::Replace($next, '(?m)^pub const COMMIT: str = .*$', "pub const COMMIT: str = `"$Commit`"")
    $next = [regex]::Replace($next, '(?m)^pub const BUILT: str = .*$', "pub const BUILT: str = `"$Day`"")
    [IO.File]::WriteAllText($versionFile, $next, [Text.UTF8Encoding]::new($false))

    & $blood pkg fetch
    if ($LASTEXITCODE -ne 0) { throw 'blood pkg fetch failed' }

    $exe = Join-Path $stage 'hades.exe'
    & $blood build hades.app.main.main --release -o $exe
    if ($LASTEXITCODE -ne 0 -or !(Test-Path $exe)) { throw 'blood build failed' }

    $helper = Join-Path $stage 'hades-sandbox.exe'
    & $clang -O2 -o $helper (Join-Path $root 'pkg\engine\win\sandbox_helper.c') -luserenv -ladvapi32
    if ($LASTEXITCODE -ne 0 -or !(Test-Path $helper)) { throw 'the Windows sandbox helper did not build' }

    & (Join-Path $root 'scripts\embed-windows-icon.ps1') -Exe $exe -Ico (Join-Path $root 'pkg\app\icon\hades.ico')

    $short = $Commit.Substring(0, 12)
    $said = (& $exe --version | Select-Object -First 1)
    if ($said -ne "Hades $Version ($short, $Day)") { throw "the program says: $said" }

    Copy-Item (Join-Path $root 'LICENSE') (Join-Path $stage 'LICENSE')
    Copy-Item (Join-Path $root 'site\licences.md') (Join-Path $stage 'licences.md')
    Copy-Item (Join-Path $root 'pkg\app\icon\hades-512.png') (Join-Path $stage 'hades.png')
    $icon = Join-Path $root 'pkg\app\icon\hades.ico'
    Copy-Item $icon (Join-Path $stage 'hades.ico')
    foreach ($notice in @('LICENSE', 'licences.md')) {
        $path = Join-Path $stage $notice
        if (!(Test-Path $path) -or (Get-Item $path).Length -eq 0) { throw "the notice $notice is missing or empty" }
    }
    [IO.File]::WriteAllText((Join-Path $stage 'version'), "$Version`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $stage 'system'), "windows-x64`n", [Text.UTF8Encoding]::new($false))

    $makensis = Get-Command makensis -ErrorAction SilentlyContinue
    if (!$makensis) { throw 'NSIS (makensis.exe) is needed to make the Windows installer.' }
    $name = "hades-$Version-windows-x64-setup.exe"
    $setup = Join-Path $outFull $name
    if (Test-Path $setup) { Remove-Item -Force $setup }
    & $makensis.Source "/DVERSION=$Version" "/DSRC=$stage" "/DOUTFILE=$setup" "/DICON=$icon" (Join-Path $root 'scripts\installer-windows.nsi')
    if ($LASTEXITCODE -ne 0 -or !(Test-Path $setup)) { throw 'the Windows installer did not build' }
    $hash = (Get-FileHash -Algorithm SHA256 $setup).Hash.ToLowerInvariant()
    Write-Output "$hash  $name"
}
finally {
    [IO.File]::WriteAllText($versionFile, $original, [Text.UTF8Encoding]::new($false))
}

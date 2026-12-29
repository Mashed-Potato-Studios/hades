# Puts the Hades icon resource into a Windows program, so Explorer and the taskbar show it.
# Usage: embed-windows-icon.ps1 -Exe hades.exe -Ico hades.ico
param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Ico
)

$ErrorActionPreference = 'Stop'
if (!(Test-Path $Exe)) { throw "$Exe is missing." }
if (!(Test-Path $Ico)) { throw "$Ico is missing." }

if (-not ('HadesResourceUpdater' -as [type])) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class HadesResourceUpdater {
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern IntPtr BeginUpdateResource(string fileName, bool deleteExisting);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool UpdateResource(IntPtr update, IntPtr type, IntPtr name, ushort language, byte[] data, uint dataSize);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool EndUpdateResource(IntPtr update, bool discard);
}
"@
}

$bytes = [IO.File]::ReadAllBytes($Ico)
if ($bytes.Length -lt 6 -or [BitConverter]::ToUInt16($bytes, 0) -ne 0 -or [BitConverter]::ToUInt16($bytes, 2) -ne 1) {
    throw "$Ico is not a Windows icon file."
}
$count = [int][BitConverter]::ToUInt16($bytes, 4)
if ($count -le 0 -or $bytes.Length -lt 6 + 16 * $count) { throw "$Ico has no pictures." }

$images = @()
for ($i = 0; $i -lt $count; $i++) {
    $off = 6 + 16 * $i
    $length = [BitConverter]::ToUInt32($bytes, $off + 8)
    $position = [BitConverter]::ToUInt32($bytes, $off + 12)
    if ([uint64]$position + [uint64]$length -gt [uint64]$bytes.Length) { throw "$Ico is damaged." }
    $images += ,@($bytes[$off], $bytes[$off + 1], $bytes[$off + 2], $bytes[$off + 3],
        [BitConverter]::ToUInt16($bytes, $off + 4), [BitConverter]::ToUInt16($bytes, $off + 6), $length, $position)
}

$handle = [HadesResourceUpdater]::BeginUpdateResource($Exe, $false)
if ($handle -eq [IntPtr]::Zero) {
    throw "Windows refused to open $Exe for its icon (error $([Runtime.InteropServices.Marshal]::GetLastWin32Error()))."
}
$finished = $false
try {
    $group = [IO.MemoryStream]::new()
    $writer = [IO.BinaryWriter]::new($group)
    $writer.Write([UInt16]0)
    $writer.Write([UInt16]1)
    $writer.Write([UInt16]$count)
    for ($i = 0; $i -lt $count; $i++) {
        $image = $images[$i]
        $id = $i + 1
        $data = [byte[]]::new([int]$image[6])
        [Array]::Copy($bytes, [int]$image[7], $data, 0, [int]$image[6])
        if (-not [HadesResourceUpdater]::UpdateResource($handle, [IntPtr]3, [IntPtr]$id, 0, $data, [uint32]$image[6])) {
            throw "Windows refused icon picture $id (error $([Runtime.InteropServices.Marshal]::GetLastWin32Error()))."
        }
        $writer.Write([byte]$image[0])
        $writer.Write([byte]$image[1])
        $writer.Write([byte]$image[2])
        $writer.Write([byte]$image[3])
        $writer.Write([UInt16]$image[4])
        $writer.Write([UInt16]$image[5])
        $writer.Write([UInt32]$image[6])
        $writer.Write([UInt16]$id)
    }
    $writer.Flush()
    $groupBytes = $group.ToArray()
    if (-not [HadesResourceUpdater]::UpdateResource($handle, [IntPtr]14, [IntPtr]1, 0, $groupBytes, [uint32]$groupBytes.Length)) {
        throw "Windows refused the icon group (error $([Runtime.InteropServices.Marshal]::GetLastWin32Error()))."
    }
    $finished = [HadesResourceUpdater]::EndUpdateResource($handle, $false)
    if (-not $finished) {
        throw "Windows did not save the icon (error $([Runtime.InteropServices.Marshal]::GetLastWin32Error()))."
    }
}
catch {
    if (-not $finished) { [HadesResourceUpdater]::EndUpdateResource($handle, $true) | Out-Null }
    throw
}

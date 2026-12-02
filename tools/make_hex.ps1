param([string]$ElfPath, [string]$HexPath)

$ElfPath = (Resolve-Path $ElfPath).Path
$HexPath = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $HexPath))
$binPath = [System.IO.Path]::ChangeExtension($HexPath, ".bin")

# Produce binary dump
riscv-none-elf-objcopy -O binary $ElfPath $binPath

$bytes = [System.IO.File]::ReadAllBytes($binPath)
$sb = New-Object System.Text.StringBuilder

for ($i = 0; $i -lt $bytes.Length; $i += 4) {
    # Pack little-endian into 32-bit word
    $word = [uint32]$bytes[$i] -bor
            ([uint32]$bytes[$i+1] -shl 8) -bor
            ([uint32]$bytes[$i+2] -shl 16) -bor
            ([uint32]$bytes[$i+3] -shl 24)
    [void]$sb.AppendLine(("{0:X8}" -f $word))
}

[System.IO.File]::WriteAllText($HexPath, $sb.ToString())
Write-Host "Wrote $HexPath ($($bytes.Length/4) words)"
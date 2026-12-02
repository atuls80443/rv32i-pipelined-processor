param(
    [Parameter(Mandatory=$true)][string]$ElfPath,
    [Parameter(Mandatory=$true)][string]$HexPath,
    [string]$ToolchainPrefix = $env:RISCV_PREFIX
)
$ErrorActionPreference = "Stop"
$elf = (Resolve-Path -LiteralPath $ElfPath).Path
$hex = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $HexPath))
$buildArgs = @((Join-Path $PSScriptRoot 'build.py'), 'hex', '--elf', $elf, '--hex', $hex)
if ($ToolchainPrefix) { $buildArgs += @('--prefix', $ToolchainPrefix) }
& python @buildArgs
if ($LASTEXITCODE -ne 0) { throw "Memory image conversion failed (exit $LASTEXITCODE)" }

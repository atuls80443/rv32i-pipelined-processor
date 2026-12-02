param([string]$ToolchainPrefix = $env:RISCV_PREFIX)
$ErrorActionPreference = "Stop"
$buildArgs = @((Join-Path $PSScriptRoot 'tools/build.py'), 'test')
if ($ToolchainPrefix) { $buildArgs += @('--prefix', $ToolchainPrefix) }
& python @buildArgs
exit $LASTEXITCODE

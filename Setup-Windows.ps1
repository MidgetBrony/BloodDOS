[CmdletBinding()]
param(
    [string]$CacheDirectory = (Join-Path $PSScriptRoot '.toolchain/downloads'),
    [string]$SevenZip = "$env:ProgramFiles\7-Zip\7z.exe"
)
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '.toolchain'
if (!(Test-Path -LiteralPath $SevenZip -PathType Leaf)) { throw 'Install 7-Zip or pass -SevenZip path. LLVM is extracted, never installed.' }
New-Item -ItemType Directory -Force $root,$CacheDirectory | Out-Null
function Acquire([string]$Url,[string]$Digest) {
    $path = Join-Path $CacheDirectory ([uri]$Url).Segments[-1]
    if (!(Test-Path -LiteralPath $path)) {
        $partial = "$path.partial"
        Invoke-WebRequest -Uri $Url -OutFile $partial
        if ((Get-FileHash -LiteralPath $partial).Hash -ne $Digest) { throw "Hash mismatch for $partial" }
        Move-Item -LiteralPath $partial -Destination $path
    }
    if ((Get-FileHash -LiteralPath $path).Hash -ne $Digest) { throw "Hash mismatch: $path" }
    return (Resolve-Path -LiteralPath $path).Path
}
$blood = Acquire 'https://github.com/anomalyco/blood/releases/download/v0.0.26/blood-0.0.26-windows-x86_64.zip' '99ce754484151e748bb0a02d67c5e2889c25ba56f1b1a805a28bc4d96d3f3cbb'
$llvm = Acquire 'https://github.com/llvm/llvm-project/releases/download/llvmorg-20.1.8/LLVM-20.1.8-win64.exe' '3197846a2b19063687dd56e93e34cd941e3548d907f23a6131571321bdf9fe7b'
$dosbox = Acquire 'https://github.com/dosbox-staging/dosbox-staging/releases/download/v0.83.1/dosbox-staging-windows-x64-v0.83.1.zip' '22026101687c74f6d7b5443a114a3236f419d3651b20d09aec973031e8a1aec0'
# Refuse to overlay existing tools, so a partial or different install cannot be silently reused.
foreach ($name in @('blood','llvm','dosbox')) {
    if (Test-Path -LiteralPath (Join-Path $root $name)) { throw "Tool directory already exists: $name. Use Env-Windows.ps1 for existing tools, or choose a fresh checkout." }
}
Expand-Archive -LiteralPath $blood -DestinationPath (Join-Path $root 'blood')
& $SevenZip x $llvm "-o$(Join-Path $root 'llvm')" 'bin\clang.exe' 'bin\ld.lld.exe' 'bin\llvm-nm.exe' 'bin\*.dll' 'LICENSE*' -y
if ($LASTEXITCODE) { throw 'LLVM extraction failed' }
Expand-Archive -LiteralPath $dosbox -DestinationPath (Join-Path $root 'dosbox')
. "$PSScriptRoot\Env-Windows.ps1"
& $env:BLOOD --version
if ($LASTEXITCODE) { throw 'Blood launch failed' }
& "$env:LLVM_BIN\clang.exe" --version
if ($LASTEXITCODE) { throw 'LLVM launch failed' }
Write-Host 'Verified archive hashes and extracted project-local toolchain. Run . .\Env-Windows.ps1 in each new shell.'

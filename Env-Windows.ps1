# Dot-source this file: . .\Env-Windows.ps1
$root = Join-Path $PSScriptRoot '.toolchain'
$blood = @(Get-ChildItem (Join-Path $root 'blood') -Filter blood.exe -File -Recurse)
$llvm = Join-Path $root 'llvm/bin'
$dosbox = @(Get-ChildItem (Join-Path $root 'dosbox') -Filter dosbox.exe -File -Recurse)
if ($blood.Count -ne 1 -or $dosbox.Count -ne 1 -or !(Test-Path "$llvm/clang.exe") -or !(Test-Path "$llvm/ld.lld.exe") -or !(Test-Path "$llvm/llvm-nm.exe")) {
    throw 'Local toolchain not found; run Setup-Windows.ps1 or set BLOOD, LLVM_BIN and DOSBOX manually.'
}
$env:BLOOD = $blood[0].FullName
$env:LLVM_BIN = (Resolve-Path $llvm).Path
$env:DOSBOX = $dosbox[0].FullName

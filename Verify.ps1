# Run from Windows PowerShell or pwsh. All PATH changes are child-process only.
[CmdletBinding()]
param(
    [string]$Ref,
    [string]$BaselineRef,
    [string]$Python,
    [string]$Git,
    [switch]$LocalOnly,
    [string]$LuaDir = "$env:LOCALAPPDATA\DuelsReimagined\lua51"
)
$ErrorActionPreference = 'Stop'
$runtimeFile = "$HOME\.cache\codex-runtimes\codex-primary-runtime\selected-framework"
$runtime = if (Test-Path -LiteralPath $runtimeFile) {
    (Get-Content -Raw -LiteralPath $runtimeFile).Trim() + '\dependencies'
}
if (!$Python) {
    $Python = @(
        if ($runtime) { "$runtime\python\python.exe" }
        Get-Command python.exe -All -ErrorAction SilentlyContinue |
            Where-Object { $_.Source -notlike '*\Microsoft\WindowsApps\python.exe' } |
            ForEach-Object Source
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
}
if (!$Git) {
    $Git = @(
        if ($runtime) { "$runtime\native\git\cmd\git.exe" }
        Get-Command git.exe -All -ErrorAction SilentlyContinue | ForEach-Object Source
        Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | ForEach-Object FullName
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
}
if (!$Python) { throw 'FAIL - specify -Python with the path to Python 3.12 or later.' }
if (!$Git) { throw 'FAIL - specify -Git with the path to git.exe.' }
$options = @('--git', $Git, '--lua-dir', $LuaDir)
if ($Ref) { $options += @('--ref', $Ref) }
if ($BaselineRef) { $options += @('--baseline', $BaselineRef) }
if ($LocalOnly) { $options += '--local-only' }
& $Python -I -X utf8 "$PSScriptRoot\tools\verify_windows.py" @options
exit $LASTEXITCODE

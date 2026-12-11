# Builds TalonLauncher.exe (beside TalonLauncher.ps1) with TalonLauncher.ico as its icon, using the C# compiler
# that ships with Windows (.NET Framework 4). Run again after changing TalonLauncher.cs or the icon.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$csc  = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
$out  = Join-Path $root 'TalonLauncher.exe'
& $csc /nologo /target:winexe /optimize+ /platform:anycpu `
    "/win32icon:$(Join-Path $root 'TalonLauncher.ico')" "/out:$out" `
    /reference:System.Windows.Forms.dll (Join-Path $PSScriptRoot 'TalonLauncher.cs')
if ($LASTEXITCODE -ne 0) { throw "csc failed ($LASTEXITCODE)" }
"Built $out"

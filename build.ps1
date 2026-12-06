param(
    [string]$OutputPath = (Join-Path $PSScriptRoot 'ZS2-Cheat-GUI.exe')
)

$ErrorActionPreference = 'Stop'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path -LiteralPath $compiler -PathType Leaf)) {
    throw 'The 64-bit .NET Framework C# compiler was not found.'
}

$source = Join-Path $PSScriptRoot 'src\Launcher.cs'
$manifest = Join-Path $PSScriptRoot 'src\Launcher.manifest'
$gui = Join-Path $PSScriptRoot 'src\ZS2-Cheat-GUI.ps1'
$exe = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)

& $compiler /nologo /target:winexe /platform:x64 /optimize+ /reference:System.Windows.Forms.dll `
    "/win32manifest:$manifest" "/resource:$gui,ZS2-Cheat-GUI.ps1" "/out:$exe" $source
if ($LASTEXITCODE -ne 0) { throw "Compilation failed with exit code $LASTEXITCODE." }

Write-Output $exe

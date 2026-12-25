# Puts the project's tools on PATH for this PowerShell window only.
# Usage:  . .\tools\env.ps1
# Set OSS_CAD_SUITE, GRAPHVIZ_HOME or DRAWIO_EXE first if yours are elsewhere.
if (-not $env:OSS_CAD_SUITE) { $env:OSS_CAD_SUITE = Join-Path $env:USERPROFILE 'oss-cad-suite' }
if (-not $env:GRAPHVIZ_HOME) { $env:GRAPHVIZ_HOME = Join-Path $env:USERPROFILE 'Graphviz' }
if (-not $env:DRAWIO_EXE)    { $env:DRAWIO_EXE    = Join-Path $env:LOCALAPPDATA 'Programs\draw.io\draw.io.exe' }

$suiteEnv = Join-Path $env:OSS_CAD_SUITE 'environment.ps1'
if (-not (Test-Path $suiteEnv)) { throw "OSS CAD Suite not found at $env:OSS_CAD_SUITE" }
if (($env:PATH -split ';') -notcontains (Join-Path $env:OSS_CAD_SUITE 'bin')) {
    $env:YOSYSHQ_ROOT = $env:OSS_CAD_SUITE
    . $suiteEnv
    $env:PATH = (Join-Path $env:GRAPHVIZ_HOME 'bin') + ';' + $env:PATH
    # Without this, Verilator looks for its library files in a path that does not exist on Windows.
    $env:VERILATOR_ROOT = (Join-Path $env:OSS_CAD_SUITE 'share\verilator').Replace('\', '/')
}

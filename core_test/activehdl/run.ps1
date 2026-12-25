# Starts Active-HDL and runs one macro of this folder. Usage (from any folder):
#   .\core_test\activehdl\run.ps1                  all five testbenches (run.do)
#   .\core_test\activehdl\run.ps1 waves_multi      waveforms of the multi-cycle CPU
#   .\core_test\activehdl\run.ps1 waves_pipe       waveforms of the pipelined CPU
param([string]$Macro = 'run')
$root = Split-Path (Split-Path $PSScriptRoot)
$avhdl = 'C:\Aldec\Active-HDL-Student-Edition\bin\avhdl.exe'
$design = Join-Path $root 'build\activehdl'
if (Get-Process avhdl_core -ErrorAction SilentlyContinue) { 'Close Active-HDL first.'; exit 1 }
if (Test-Path $design) { Remove-Item $design -Recurse -Force }     # generated files only
New-Item -ItemType Directory -Force $design | Out-Null
$env:PROJECT_ROOT = $root.Replace('\', '/')
$missing = 'alu', 'reg_file', 'extend', 'imem', 'dmem' | Where-Object { -not (Test-Path "$root\rtl\$_.v") }
$env:MODULES = if ($missing) { 'core_test/temp_modules' } else { 'rtl' }
Start-Process $avhdl -ArgumentList '-nosplash', '-do', "`"do core_test/activehdl/$Macro.do`"" -WorkingDirectory $root
"Modules: $env:MODULES"
"Active-HDL is starting. Console output: build\activehdl\console.log"

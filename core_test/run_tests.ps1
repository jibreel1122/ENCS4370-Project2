# Runs every test of the CPU core and saves the logs in core_test/results.
# Usage (from any folder):  .\core_test\run_tests.ps1            all tests
#                           .\core_test\run_tests.ps1 multi*     only the tests with matching names
# Uses the real modules in rtl/ when they exist; otherwise the temporary stand-ins in
# core_test/temp_modules. Each log says which ones were used.
param([string]$Only = '*')
$root = Split-Path $PSScriptRoot

# Icarus Verilog and Verilator come from the OSS CAD Suite. Set OSS_CAD_SUITE if it is in another folder.
if (-not $env:OSS_CAD_SUITE) { $env:OSS_CAD_SUITE = Join-Path $env:USERPROFILE 'oss-cad-suite' }
if (-not (Test-Path "$env:OSS_CAD_SUITE\environment.ps1")) { throw "OSS CAD Suite not found at $env:OSS_CAD_SUITE" }
if (($env:PATH -split ';') -notcontains "$env:OSS_CAD_SUITE\bin") {
    $env:YOSYSHQ_ROOT = $env:OSS_CAD_SUITE
    . "$env:OSS_CAD_SUITE\environment.ps1"
}
$env:VERILATOR_ROOT = "$env:OSS_CAD_SUITE\share\verilator".Replace('\', '/')     # wrong by default on Windows

Push-Location $root
New-Item -ItemType Directory -Force build, core_test/results | Out-Null
$failed = @()

$modules = @(); $origin = @()
foreach ($m in 'alu', 'reg_file', 'extend', 'imem', 'dmem') {
    if (Test-Path "rtl/$m.v") { $modules += "rtl/$m.v"; $origin += "$m = rtl" }
    else { $modules += "core_test/temp_modules/$m.v"; $origin += "$m = temporary stand-in" }
}
$multi = @('rtl/cpu.v', 'rtl/control.v', 'rtl/datapath.v') + $modules
$pipe  = @(Get-ChildItem rtl/pipeline/*.v | ForEach-Object { "rtl/pipeline/$($_.Name)" }) + $modules

# Runs one command line, saves its output and checks that the log contains the pass text.
function Invoke-Test($name, $command, $passText) {
    if ($name -notlike $Only) { return }
    $log = "core_test/results/$name.log"
    $output = cmd /c "($command) 2>&1"
    $header = "Command: $command", "Modules: $($origin -join ', ')", ''
    [IO.File]::WriteAllLines((Join-Path $root $log), [string[]]($header + $output))
    $ok = ($LASTEXITCODE -eq 0) -and (($output -join "`n") -match $passText)
    if (-not $ok) { $script:failed += $name }
    '{0,-5} {1,-16} {2}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $name, (($output | Select-String 'RESULT|random programs' | ForEach-Object { $_.Line }) -join '  ')
}
function Build($top, $define, $files) {
    "iverilog -g2001 -Wall -Wno-timescale $define -I rtl -s $top -o build/$top$define.vvp core_test/$top.v $($files -join ' ')"
}

python core_test/asm.py (Get-ChildItem core_test/programs/*.asm | ForEach-Object { "core_test/programs/$($_.Name)" }) | Out-Null

"Modules: $($origin -join ', ')"
$lint = 'verilator_bin --lint-only -Wall -Irtl'
Invoke-Test 'multi_lint'    "$lint --top-module cpu $($multi -join ' ') && echo RESULT: PASS" 'RESULT: PASS'
Invoke-Test 'multi_control' "$(Build 'tb_control' '' 'rtl/control.v') && vvp -n build/tb_control.vvp" 'RESULT: PASS'
Invoke-Test 'multi_core'    "$(Build 'tb_core' '' $multi) && vvp -n build/tb_core.vvp" 'RESULT: PASS'
Invoke-Test 'multi_random'  "$(Build 'tb_trace' '' $multi) && python core_test/random_check.py build/tb_trace.vvp multi" 'RESULT: PASS'

if (Test-Path rtl/pipeline/pipe_cpu.v) {
    $d = '-DPIPELINE'
    Invoke-Test 'pipe_lint'   "$lint --top-module pipe_cpu $($pipe -join ' ') && echo RESULT: PASS" 'RESULT: PASS'
    Invoke-Test 'pipe_logic'  "$(Build 'tb_pipe_logic' $d 'rtl/pipeline/pipe_control.v rtl/pipeline/pipe_hazard.v') && vvp -n build/tb_pipe_logic$d.vvp" 'RESULT: PASS'
    Invoke-Test 'pipe_core'   "$(Build 'tb_core' $d $pipe) && vvp -n build/tb_core$d.vvp" 'RESULT: PASS'
    Invoke-Test 'pipe_hazard' "$(Build 'tb_hazard' $d $pipe) && vvp -n build/tb_hazard$d.vvp" 'RESULT: PASS'
    Invoke-Test 'pipe_random' "$(Build 'tb_trace' $d $pipe) && python core_test/random_check.py build/tb_trace$d.vvp pipe" 'RESULT: PASS'
}
Pop-Location
if ($failed) { "FAILED: $($failed -join ', ')"; exit 1 }
if ($Only -eq '*') { 'ALL TESTS PASSED' } else { "PASSED: tests matching $Only" }

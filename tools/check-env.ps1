# Checks that every tool needed for the project works, using a throwaway counter.
# Usage:  powershell -File tools\check-env.ps1     (exit code 0 = all passed)
. (Join-Path $PSScriptRoot 'env.ps1')
$out = Join-Path (Split-Path $PSScriptRoot) 'build\env-check'
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory $out | Out-Null
Push-Location $out
$script:failed = 0
function Test-Step($name, [scriptblock]$body) {
    $ok = $false; $err = ''
    try { $ok = [bool](& $body) } catch { $err = " ($_)" }
    if (-not $ok) { $script:failed++ }
    '{0}  {1}{2}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $name, $err
}
function Test-Output($file) { (Test-Path $file) -and (Get-Item $file).Length -gt 200 }

$counter = @'
module cnt(input clk, input rst, output reg [3:0] q);
  always @(posedge clk) if (rst) q <= 0; else q <= q + 1;
endmodule

'@
$tb = @'
module tb;
  reg clk = 0, rst = 1; wire [3:0] q;
  cnt u(clk, rst, q);
  always #5 clk = ~clk;
  initial begin
    $dumpfile("cnt.vcd"); $dumpvars(0, tb);
    #12 rst = 0; #50;
    if (q === 4'd5) $display("RESULT_OK"); else $display("RESULT_BAD");
    $finish;
  end
endmodule
'@
$ascii = [Text.Encoding]::ASCII
[IO.File]::WriteAllText("$out\cnt.v", $counter, $ascii)
[IO.File]::WriteAllText("$out\bad.v", $counter.Replace('q + 1', 'q + 2'), $ascii)
[IO.File]::WriteAllText("$out\tb.v", $tb, $ascii)
[IO.File]::WriteAllText("$out\fsm.dot", 'digraph { rankdir=LR; FETCH -> DECODE -> EXECUTE -> FETCH }', $ascii)
[IO.File]::WriteAllText("$out\d.drawio", '<mxfile><diagram name="P"><mxGraphModel><root><mxCell id="0"/><mxCell id="1" parent="0"/><mxCell id="a" value="ALU" vertex="1" parent="1"><mxGeometry x="40" y="40" width="80" height="60" as="geometry"/></mxCell></root></mxGraphModel></diagram></mxfile>', $ascii)

Test-Step 'Icarus: broken design is reported as wrong' { iverilog -g2005 -o bad.vvp bad.v tb.v; (vvp bad.vvp) -contains 'RESULT_BAD' }
Test-Step 'Icarus: correct design passes'              { iverilog -g2005 -Wall -o cnt.vvp cnt.v tb.v; (vvp cnt.vvp) -contains 'RESULT_OK' }
Test-Step 'Waveform file (VCD) written'                { Test-Output cnt.vcd }
Test-Step 'Verilator lint'                             { verilator_bin --lint-only -Wall --top-module cnt cnt.v | Out-Null; $LASTEXITCODE -eq 0 }
Test-Step 'Yosys synthesis'                            { yosys -q -p 'read_verilog cnt.v; prep -top cnt; write_json cnt.json'; Test-Output cnt.json }
Test-Step 'netlistsvg logic diagram'                   { netlistsvg.cmd cnt.json -o cnt.svg; Test-Output cnt.svg }
Test-Step 'Graphviz state diagram'                     { dot -Tpng fsm.dot -o fsm.png; Test-Output fsm.png }
Test-Step 'draw.io export'                             { & $env:DRAWIO_EXE -x -f png -o d.png d.drawio | Out-Null; Test-Output d.png }
Test-Step 'GTKWave present'                            { [bool](Get-Command gtkwave -ErrorAction SilentlyContinue) }
Test-Step 'Python 3 with report libraries'            { (python -c 'import sys, docx, pymupdf, matplotlib; print(sys.version_info[0])') -eq '3' }
Pop-Location
if ($script:failed) { "$($script:failed) check(s) failed"; exit 1 } else { 'All checks passed' }

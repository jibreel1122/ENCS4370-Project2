"""Saves the Active-HDL console output in core_test/results/activehdl.log and compares every line
that the testbenches printed with the Icarus logs. Usage: python core_test/activehdl/save_log.py"""
import os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
text = open('build/activehdl/console.log', encoding='utf8', errors='replace').read().replace('\r', '')
if text.count('\n# TEST ') != 5 or '# MACRO FINISHED' not in text:
    sys.exit('RESULT: FAIL  no complete test run found (start it with run.ps1); the saved log was not changed')
ok, summary = True, []
for part in text.split('\n# TEST ')[1:]:
    name = part.split('\n')[0].strip()
    # Text printed by $display. The other KERNEL lines are messages of the simulator itself.
    printed = [l[len('# KERNEL: '):].rstrip() for l in part.split('\n') if l.startswith('# KERNEL: ')]
    printed = [l for l in printed if l]              # empty lines are ignored in both logs
    icarus = [l.rstrip() for l in open(f'core_test/results/{name}.log', encoding='utf8').read().split('\n')[3:]]
    icarus = [l for l in icarus if l and '$finish called' not in l]
    first = printed.index(icarus[0]) if icarus[0] in printed else 0
    same = printed[first:first + len(icarus)] == icarus
    passed = any(l.startswith('RESULT: PASS') for l in printed)
    ok = ok and same and passed
    summary.append(f'{name:14} {"PASS" if passed else "FAIL"}   {len(icarus)} lines '
                   f'{"identical to" if same else "DIFFERENT from"} the Icarus log')
summary.append('RESULT: PASS' if ok else 'RESULT: FAIL')
root = os.getcwd()
for r in (root, root.replace('\\', '/')):
    text = text.replace(r, '<project>')
with open('core_test/results/activehdl.log', 'w', encoding='utf8', newline='\n') as f:
    f.write('\n'.join(summary) + '\n\nConsole output of core_test/activehdl/run.do:\n\n' + text)
print('\n'.join(summary))
sys.exit(not ok)

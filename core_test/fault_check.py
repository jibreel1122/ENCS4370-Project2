"""Checks that the core tests can fail: puts one fault at a time into a copy of the RTL and runs the tests.

Usage:  python core_test/fault_check.py        (from the project folder, tools on PATH)
The project files are not changed; the copies are made in a temporary folder.
"""
import os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
work = tempfile.mkdtemp()
T=[f'rtl/{m}.v' if os.path.exists(f'{root}/rtl/{m}.v') else f'core_test/temp_modules/{m}.v' for m in ('alu','reg_file','extend','imem','dmem')]
MULTI=['rtl/cpu.v','rtl/control.v','rtl/datapath.v']; PIPE=[f'rtl/pipeline/pipe_{m}.v' for m in ('cpu','control','hazard','datapath')]
M=[('rtl/control.v',a,b) for a,b in [
 ("ALUSrcB = 2'd2; ","ALUSrcB = 2'd1; "),("ExtOp    = 2'd2;","ExtOp    = 2'd1;"),("PCSource = 2'd1;                  // PC <- PC + 1","PCSource = 2'd0;                  // PC <- PC + 1"),
 ("RegDst   = 1'b1;","RegDst   = 1'b0;"),("ADDR, MEM_READ: begin","ADDR: begin"),("(Opcode == `OP_LB) ? 2'd2 : 2'd1","2'd1"),
 ("(Opcode == `OP_MOVZ) ? BZero : 1'b1","1'b1"),("? SWAP_WB   : LOAD_WB","? LOAD_WB   : LOAD_WB"),("(Opcode == `OP_BEQ) ? Zero : ~Zero","1'b1"),
 ("`OP_CLR: ALUOp = `ALU_AND;","`OP_CLR: ALUOp = `ALU_NOR;"),("default:  ExtOp = 2'd1; ","default:  ExtOp = 2'd0; "),("(Opcode == `OP_SW)  || (Opcode == `OP_SWAP) ||","(Opcode == `OP_SW)  ||"),
 ("JR_PC: begin\n                PCSource = 2'd2;","JR_PC: begin\n                PCSource = 2'd1;")]]
M+=[('rtl/datapath.v',a,b) for a,b in [("RegDst ? 3'd7","RegDst ? 3'd6"),("if (IRWrite) IR","IR"),("assign BZero = (B ==","assign BZero = (A =="),("MDR[7:0]","MDR[15:8]")]]
M+=[('rtl/pipeline/pipe_control.v',a,b) for a,b in [
 ("assign UsesRt   = RType || MemWrite || Branch;","assign UsesRt   = 1'b1;"),("assign UsesRt   = RType || MemWrite || Branch;","assign UsesRt   = RType || Branch;"),
 ("|| Branch || Jr;","|| Branch;"),("assign MemRead  = LW || LB || SWAP;","assign MemRead  = LW || LB || SW || SWAP;"),("MemRead || Link;","MemRead;"),("assign RegDst   = Link;","assign RegDst   = 1'b0;"),
 ("(ANDI || ORI) ? 2'd0","(ANDI) ? 2'd0"),("LB   ? 2'd2","LB   ? 2'd1"),("assign RBSrc    = MemWrite || Branch;","assign RBSrc    = MemWrite;")]]
M+=[('rtl/pipeline/pipe_hazard.v',a,b) for a,b in [
 ("EX_RW  == RA && RA != 3'd0) ForwardA = 2'd1","EX_RW  == RA) ForwardA = 2'd1"),("WB_RW  == RB && RB != 3'd0) ForwardB = 2'd3","WB_RW  == RB && 1'b0) ForwardB = 2'd3"),
 ("MEM_RW == RA && RA != 3'd0) ForwardA = 2'd2","MEM_RW == RA && 1'b0) ForwardA = 2'd2"),("MEM_RW == RB && RB != 3'd0) ForwardB = 2'd2","MEM_RW == RB) ForwardB = 2'd2"),
 ("WB_RW  == RA && RA != 3'd0) ForwardA = 2'd3","WB_RW  == RA) ForwardA = 2'd3"),("EX_MemRead && (","1'b0 && ("),("(UsesRs && ForwardA == 2'd1) ||","(ForwardA == 2'd1) ||"),
 ("assign Kill1 = Kill2 || Jump;","assign Kill1 = Kill2;"),("assign Kill2 = Taken || EX_Jr;","assign Kill2 = Taken;"),("(EX_Bne && !EX_Zero)","(EX_Bne)"),
 ("if      (Taken) PCSrc = 2'd3;","if      (Jump)  PCSrc = 2'd1;\n        else if (Taken) PCSrc = 2'd3;")]]
M+=[('rtl/pipeline/pipe_datapath.v',a,b) for a,b in [
 (" && !(IDEX_Movz && IDEX_B != 16'd0)",""),("EXMEM_RegWrite <= EX_RegWrite; ","EXMEM_RegWrite <= IDEX_RegWrite; "),("else if (!Stall) PC <= NextPC","else PC <= NextPC"),
 ("if (reset || Stall || Kill2)","if (reset || Kill2)"),("if (reset || Stall || Kill2)","if (reset || Stall)"),("IDEX_Link ? IDEX_NPC","IDEX_Link ? IDEX_BTA"),("assign Target = IFID_PC + Imm","assign Target = IFID_NPC + Imm"),
 ("2'd2:    A = MEM_Data","2'd2:    A = EXMEM_Result"),("2'd2:    NextPC = IDEX_A","2'd2:    NextPC = BusA"),("end else if (!Stall) begin\n            IFID_PC","end else begin\n            IFID_PC")]]
M+=[(f,a,b) for f,w,ad in (('rtl/cpu.v','MemWrite','ALUOut'),('rtl/pipeline/pipe_cpu.v','MEM_MemWrite','DataAddress')) for a,b in [
 (f"({w} & ~reset)",f"({w})"),(f"({w} & ~reset)",f"({w} & ~reset & ({ad} != 16'hFFFF))")]]
env=dict(os.environ)
def run(cmd,cwd): return subprocess.run(cmd,cwd=cwd,capture_output=True,text=True,env=env,timeout=60).stdout
def one(k):
    f,a,b=M[k]; d=os.path.join(work,f'm{k}'); shutil.rmtree(d,ignore_errors=True)
    shutil.copytree(os.path.join(root,'rtl'),d+'/rtl'); shutil.copytree(os.path.join(root,'core_test'),d+'/core_test',ignore=shutil.ignore_patterns('results','__pycache__'))
    p=os.path.join(d,f); s=open(p).read(); assert s.count(a)==1,(k,a,s.count(a)); open(p,'w').write(s.replace(a,b))
    pipe='pipeline' in f; src=(PIPE if pipe else MULTI)+T; df=['-DPIPELINE'] if pipe else []
    hits=[]
    for top,files in ([('tb_pipe_logic',PIPE[1:3]),('tb_core',src),('tb_hazard',src)] if pipe else [('tb_control',['rtl/control.v']),('tb_core',src)]):
        run(['iverilog','-g2001',*df,'-I','rtl','-s',top,'-o',top+'.vvp',f'core_test/{top}.v',*files],d)
        out=run(['vvp','-n',top+'.vvp'],d)
        if 'RESULT: PASS' not in out: hits.append(top)
    run(['iverilog','-g2001',*df,'-I','rtl','-s','tb_trace','-o','t.vvp','core_test/tb_trace.v',*src],d)
    if 'RESULT: PASS' not in run([sys.executable,'core_test/random_check.py','t.vvp','pipe' if pipe else 'multi','12','1200'],d): hits.append('random')
    shutil.rmtree(d,ignore_errors=True)
    return k,f,b.split('\n')[0][:60],hits
with ThreadPoolExecutor(8) as ex: res=list(ex.map(one,range(len(M))))
shutil.rmtree(work, ignore_errors=True)
missed = 0
for k, f, b, h in res:
    missed += not h
    print(f'{os.path.basename(f):17} {re.sub(" +", " ", M[k][1].splitlines()[0]).strip()[:48]:49} -> {re.sub(" +", " ", b).strip()[:44]:45} {", ".join(h) if h else "MISSED"}')
print(f'{len(res)} faults, {len(res) - missed} detected')
print('RESULT: PASS' if not missed else 'RESULT: FAIL')
sys.exit(bool(missed))

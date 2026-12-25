"""Random cross-check of the CPU core against an independent instruction-set model.

Usage:  python random_check.py SIMULATION.vvp multi|pipe [programs] [instructions per program]

Every seed fills the whole instruction memory with random instructions and the data memory with
random words. The model below is written from the project specification, not from the Verilog.
Register writes, memory writes, PC values (multi-cycle) and cycle counts must all match.
"""
import os, random, subprocess, sys, tempfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

NAMES = {13: 'ADD', 6: 'SUB', 19: 'AND', 24: 'OR', 2: 'XOR', 28: 'NOR', 9: 'SLL', 22: 'SRL', 15: 'CLR',
         30: 'JR', 4: 'MOVZ', 17: 'ADDI', 8: 'ANDI', 26: 'ORI', 11: 'LW', 21: 'LB', 3: 'SW', 27: 'SWAP',
         12: 'BEQ', 31: 'BNE', 25: 'J', 1: 'JAL'}
OPCODE = {name: code for code, name in NAMES.items()}
ALU = ['ADD', 'SUB', 'AND', 'OR', 'XOR', 'NOR', 'SLL', 'SRL', 'CLR', 'MOVZ']
CYCLES = dict({n: 4 for n in ALU + ['ADDI', 'ANDI', 'ORI', 'SW']}, LW=5, LB=5, SWAP=5, BEQ=3, BNE=3, JR=3, J=2, JAL=2)
MASK = 0xFFFF


def signed(value, bits):
    return value - (1 << bits) if value >> (bits - 1) else value


def random_word(rng):
    name = rng.choice(list(OPCODE) + ['LW', 'SWAP', 'MOVZ', 'BEQ', 'BNE'] + ['UNUSED'] * (rng.random() < 0.3))
    if name == 'JR' and rng.random() < 0.8:                 # few JR: programs should not end in a loop
        name = 'ADD'
    regs = [rng.randrange(8) for _ in range(3)]
    if rng.random() < 0.5:                                  # few registers: many hazards
        regs = [rng.randrange(3) for _ in range(3)]
    d, s, t = regs
    forward = rng.random() < 0.85                           # most jumps and branches go forward
    if name == 'UNUSED':
        return rng.choice([c for c in range(32) if c not in NAMES]) << 11 | rng.randrange(2048)
    code = OPCODE[name] << 11
    if name == 'CLR':
        return code | d << 8
    if name == 'JR':
        return code | s << 5
    if name in ALU:
        return code | d << 8 | s << 5 | t << 2
    if name in ('J', 'JAL'):
        return code | rng.randrange(1024 if forward else 2048)
    if name in ('BEQ', 'BNE') and forward:
        return code | d << 8 | s << 5 | rng.randrange(1, 16)
    return code | d << 8 | s << 5 | rng.randrange(32)


def model(program, data, count):
    """Executes `count` instructions. Returns the expected trace and statistics."""
    r, mem, pc = [0] * 8, list(data), 0
    regs, mems, pcs, stats = [], [], [], Counter()
    multi_cycles, pipe_cycles = 0, 4                        # 4 cycles fill the pipeline
    loaded = None                                           # register loaded by the previous instruction

    def write(n, value):
        if n:
            r[n] = value & MASK
            regs.append((n, r[n]))

    used = set()
    for _ in range(count):
        w = program[pc]
        used.add(pc)
        name = NAMES.get(w >> 11, 'UNUSED')
        d, s, t = w >> 8 & 7, w >> 5 & 7, w >> 2 & 7        # d is Rd, or Rt of an I-type
        simm, zimm = signed(w & 31, 5), w & 31
        a, b, old = r[s], r[t], r[d]
        next_pc, penalty = pc + 1, 0
        address = (a + simm) & MASK

        reads = set()
        if name in ALU + ['ADDI', 'ANDI', 'ORI', 'LW', 'LB', 'SW', 'SWAP', 'BEQ', 'BNE', 'JR']: reads.add(s)
        if name in ALU: reads.add(t)
        if name in ('SW', 'SWAP', 'BEQ', 'BNE'): reads.add(d)
        if loaded and loaded in reads:                      # load-use stall
            pipe_cycles += 1
            stats['load-use stall'] += 1
        loaded = d if name in ('LW', 'LB', 'SWAP') else None

        if name == 'ADD': write(d, a + b)
        elif name == 'SUB': write(d, a - b)
        elif name == 'AND': write(d, a & b)
        elif name == 'OR': write(d, a | b)
        elif name == 'XOR': write(d, a ^ b)
        elif name == 'NOR': write(d, ~(a | b))
        elif name == 'SLL': write(d, a << (b & 15))
        elif name == 'SRL': write(d, a >> (b & 15))
        elif name == 'CLR': write(d, 0)
        elif name == 'MOVZ':
            stats['MOVZ written' if b == 0 else 'MOVZ not written'] += 1
            if b == 0: write(d, a)
        elif name == 'ADDI': write(d, a + simm)
        elif name == 'ANDI': write(d, a & zimm)
        elif name == 'ORI': write(d, a | zimm)
        elif name == 'LW': write(d, mem[address])
        elif name == 'LB': write(d, signed(mem[address] & 0xFF, 8))
        elif name in ('SW', 'SWAP'):
            word = mem[address]
            mem[address] = old
            mems.append((address, old))
            if name == 'SWAP': write(d, word)
        elif name in ('BEQ', 'BNE'):
            taken = (old == a) == (name == 'BEQ')
            stats[f'{name} taken' if taken else f'{name} not taken'] += 1
            if taken: next_pc, penalty = pc + simm, 2
        elif name == 'JR': next_pc, penalty = a, 2
        elif name in ('J', 'JAL'):
            if name == 'JAL': write(7, pc + 1)
            next_pc, penalty = pc + signed(w & 0x7FF, 11), 1

        stats[name] += 1
        multi_cycles += CYCLES.get(name, 2)
        pipe_cycles += 1 + penalty
        last_penalty = penalty
        pc = next_pc & MASK
        pcs.append(pc)
    stats['different addresses'] += len(used)
    return regs, mems, pcs, multi_cycles, pipe_cycles - last_penalty, stats


def run_seed(simulation, kind, seed, count, folder):
    rng = random.Random(seed)
    program = [random_word(rng) for _ in range(65536)]
    data = [rng.choice([0, 1, 0x7F, 0x80, 0xFFFF, rng.randrange(65536)]) for _ in range(65536)]
    paths = {}
    for name, words in (('prog', program), ('data', data)):
        paths[name] = os.path.join(folder, f'{name}{seed}.hex')
        with open(paths[name], 'w') as f:
            f.write('\n'.join(f'{w:04x}' for w in words))
    trace = os.path.join(folder, f'trace{seed}.txt')
    subprocess.run(['vvp', '-n', simulation, f'+prog={paths["prog"]}', f'+data={paths["data"]}',
                    f'+trace={trace}', f'+count={count}'], check=True, capture_output=True)
    regs, mems, pcs, cycles = [], [], [], None
    with open(trace) as f:
        for line in f:
            tag, *v = line.split()
            if tag == 'R': regs.append((int(v[0]), int(v[1], 16)))
            elif tag == 'M': mems.append((int(v[0], 16), int(v[1], 16)))
            elif tag == 'P': pcs.append(int(v[0], 16))
            elif tag == 'C': cycles = int(v[0])
    want_regs, want_mems, want_pcs, multi, pipe, stats = model(program, data, count)
    problems = []
    if regs != want_regs: problems.append('register writes')
    # When the last instruction is in WB, the pipeline may already have done the next store in MEM.
    extra = len(mems) - len(want_mems)
    if mems[:len(want_mems)] != want_mems or not 0 <= extra <= (kind == 'pipe'): problems.append('memory writes')
    if kind == 'multi' and pcs != want_pcs: problems.append('PC values')
    if cycles != (multi if kind == 'multi' else pipe): problems.append(f'cycles {cycles}')
    return seed, problems, stats, cycles


def main():
    simulation, kind = sys.argv[1:3]
    seeds = int(sys.argv[3]) if len(sys.argv) > 3 else 100
    count = int(sys.argv[4]) if len(sys.argv) > 4 else 1200
    total, cycles, failed = Counter(), 0, 0
    with tempfile.TemporaryDirectory() as folder, ThreadPoolExecutor(6) as pool:
        for seed, problems, stats, used in pool.map(
                lambda s: run_seed(simulation, kind, s, count, folder), range(1, seeds + 1)):
            total += stats
            cycles += used or 0
            if problems:
                failed += 1
                print(f'seed {seed}: MISMATCH in {", ".join(problems)}')
    print(f'{seeds} random programs, {seeds * count} instructions, CPI {cycles / (seeds * count):.2f}')
    print('Executed:', ', '.join(f'{k} {v}' for k, v in sorted(total.items())))
    missing = [n for n in OPCODE if not total[n]]
    if missing: print('NOT COVERED:', missing)
    print('RESULT: PASS' if not failed and not missing else f'RESULT: FAIL ({failed} programs)')
    sys.exit(bool(failed or missing))


if __name__ == '__main__':
    main()

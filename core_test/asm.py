"""Small two-pass assembler for the core tests.

Usage:  python asm.py file.asm [file2.asm ...]     writes file.bin next to each source

One instruction per line; '#' starts a comment; 'name:' defines a label.
Branch and jump targets are labels or numeric offsets relative to the instruction itself.
'.word 0x1234' places a raw word.
"""
import re, sys

R_OPS = {'ADD': 13, 'SUB': 6, 'AND': 19, 'OR': 24, 'XOR': 2, 'NOR': 28, 'SLL': 9, 'SRL': 22, 'MOVZ': 4}
I_OPS = {'ADDI': 17, 'ANDI': 8, 'ORI': 26}
M_OPS = {'LW': 11, 'LB': 21, 'SW': 3, 'SWAP': 27}
B_OPS = {'BEQ': 12, 'BNE': 31}
J_OPS = {'J': 25, 'JAL': 1}


def reg(text):
    if not re.fullmatch(r'R[0-7]', text):
        raise ValueError(f'bad register {text}')
    return int(text[1])


def field(value, bits, low, high):
    if not low <= value <= high:
        raise ValueError(f'{value} is outside {low}..{high}')
    return value & ((1 << bits) - 1)


def encode(op, args, address=0, labels={}):
    def offset(text):
        return labels[text] - address if text in labels else int(text, 0)

    if op in R_OPS:
        return R_OPS[op] << 11 | reg(args[0]) << 8 | reg(args[1]) << 5 | reg(args[2]) << 2
    if op == 'CLR':
        return 15 << 11 | reg(args[0]) << 8
    if op == 'JR':
        return 30 << 11 | reg(args[0]) << 5
    if op in I_OPS:
        low, high = (-16, 15) if op == 'ADDI' else (0, 31)
        return I_OPS[op] << 11 | reg(args[0]) << 8 | reg(args[1]) << 5 | field(int(args[2], 0), 5, low, high)
    if op in M_OPS:
        imm, base = re.fullmatch(r'(-?\w+)\((R\d)\)', args[1]).groups()
        return M_OPS[op] << 11 | reg(args[0]) << 8 | reg(base) << 5 | field(int(imm, 0), 5, -16, 15)
    if op in B_OPS:
        return B_OPS[op] << 11 | reg(args[0]) << 8 | reg(args[1]) << 5 | field(offset(args[2]), 5, -16, 15)
    if op in J_OPS:
        return J_OPS[op] << 11 | field(offset(args[0]), 11, -1024, 1023)
    if op == '.WORD':
        return int(args[0], 0) & 0xFFFF
    raise ValueError(f'unknown instruction {op}')


def assemble(text):
    labels, lines = {}, []
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw.split('#')[0].strip()
        while (m := re.match(r'(\w+):\s*', line)):
            labels[m[1]] = len(lines)
            line = line[m.end():]
        if line:
            lines.append((number, line))
    words = []
    for address, (number, line) in enumerate(lines):
        op, _, rest = line.partition(' ')
        args = [a.strip() for a in rest.split(',')] if rest.strip() else []
        try:
            words.append((encode(op.upper(), args, address, labels), line))
        except (ValueError, IndexError, AttributeError) as error:
            raise SystemExit(f'line {number}: {line}: {error}')
    return words


if __name__ == '__main__':
    for path in sys.argv[1:]:
        with open(path) as f:
            words = assemble(f.read())
        with open(path.replace('.asm', '.bin'), 'w', newline='\n') as f:
            for address, (word, line) in enumerate(words):
                f.write(f'{word:016b}   // {address:2d}: {line}\n')
        print(f'{path}: {len(words)} words')

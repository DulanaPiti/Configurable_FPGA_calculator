#!/usr/bin/env python3
"""Interactive DE0-Nano arithmetic via Quartus In-System Sources and Probes.
No third-party Python dependencies. All reported actual results come from JTAG.
"""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

WIDTHS = (8, 16, 32, 64, 128)
MASK32 = (1 << 32) - 1


def signed(value, bits):
    value &= (1 << bits) - 1
    return value - (1 << bits) if value & (1 << (bits - 1)) else value


def command(tag, opcode, address=0, data=0):
    return f"{tag} {(opcode << 40 | address << 32 | (data & MASK32)):063b}"


def run(commands):
    executable = shutil.which('quartus_stp')
    if not executable:
        raise RuntimeError('quartus_stp is not in PATH; use the same terminal setup as quartus_pgm.')
    with tempfile.TemporaryDirectory(prefix='dsd_') as directory:
        path = Path(directory) / 'commands.txt'
        path.write_text('\n'.join(commands) + '\n')
        result = subprocess.run(
            [executable, '-t', str(Path(__file__).with_name('jtag_bridge.tcl')), str(path)],
            text=True, capture_output=True, timeout=180)
    responses = {}
    for line in result.stdout.splitlines():
        if line.startswith('DSD_RESPONSE '):
            _, tag, bits = line.split()
            responses[tag] = int(bits, 2)
    if result.returncode:
        raise RuntimeError(result.stdout + '\n' + result.stderr)
    missing = [line.split()[0] for line in commands if line.split()[0] not in responses]
    if missing:
        raise RuntimeError(f'Missing FPGA replies: {missing}; output:\n{result.stdout}')
    return responses


def integer_commands(operation, width, mode, a, b):
    if width not in WIDTHS or operation not in ('mul', 'div'):
        raise ValueError('Choose mul/div and width 8,16,32,64,128.')
    lo, hi = (-(1 << (width-1)), (1 << (width-1))-1) if mode else (0, (1 << width)-1)
    if not (lo <= a <= hi and lo <= b <= hi):
        raise ValueError(f'Operands must be in [{lo}, {hi}] for this mode/width.')
    cmds = [command('clear', 8), command('config', 1, 8, WIDTHS.index(width) | (int(mode) << 3))]
    for name, base, value in [('a', 0, a), ('b', 4, b)]:
        for i in range(4):
            cmds.append(command(f'{name}{i}', 1, base+i, value >> (32*i)))
    cmds.append(command('execute', 2 if operation == 'mul' else 3))
    for i in range(8):
        cmds.append(command(f'r{i}', 7, i if operation == 'mul' else 8+i))
    return cmds


def integer(operation, width, mode, a, b):
    replies = run(integer_commands(operation, width, mode, a, b))
    status = replies['execute']
    if not (status >> 58) & 1:
        raise RuntimeError('FPGA did not mark its result valid.')
    words = [replies[f'r{i}'] & MASK32 for i in range(8)]
    dz, ov = (status >> 60) & 1, (status >> 59) & 1
    if operation == 'mul':
        raw = sum(word << (32*i) for i, word in enumerate(words))
        actual = signed(raw, 256) if mode else raw
        expected = a*b
        print(f'FPGA product: {actual}\nHex: 0x{raw:064x}\nExpected: {expected}')
        ok = actual == expected and not dz and not ov
    else:
        qr = sum(words[i] << (32*i) for i in range(4))
        rr = sum(words[i+4] << (32*i) for i in range(4))
        q = signed(qr, 128) if mode else qr
        r = signed(rr, 128) if mode else rr
        expected_ov = int(mode and a == -(1 << (width-1)) and b == -1)
        if b == 0:
            eq, er = (-1 if mode else (1 << width)-1), a
        else:
            eq = abs(a)//abs(b)
            if (a < 0) != (b < 0):
                eq = -eq
            er = a - eq*b
            if expected_ov:
                eq = -(1 << (width-1))
        print(f'FPGA quotient: {q}\nFPGA remainder: {r}\n'
              f'Quotient hex: 0x{qr:032x}\nRemainder hex: 0x{rr:032x}\n'
              f'Divide by zero: {dz}; overflow: {ov}\nExpected: quotient={eq}, remainder={er}')
        ok = (q, r, dz, ov) == (eq, er, int(b == 0), expected_ov)
    print('CHECK: MATCH' if ok else 'CHECK: MISMATCH')
    return ok


def matrix_commands(a, b):
    n = len(a)
    if n not in (3, 5, 7) or len(b) != n:
        raise ValueError('A and B must both be 3x3, 5x5 or 7x7.')
    for matrix in (a, b):
        if any(len(row) != n for row in matrix):
            raise ValueError('Each matrix must be square.')
        if any(type(v) is not int or not -32768 <= v <= 32767 for row in matrix for v in row):
            raise ValueError('Elements must be signed 16-bit integers (-32768..32767).')
    cmds = [command('clear', 8), command('config', 1, 8, (3,5,7).index(n) << 4)]
    for label, opcode, matrix in [('a', 4, a), ('b', 5, b)]:
        for row in range(7):
            for col in range(7):
                address = row*7+col
                value = matrix[row][col] if row < n and col < n else 0
                cmds.append(command(f'{label}{address}', opcode, address, value))
    cmds.append(command('execute', 6))
    for row in range(n):
        for col in range(n):
            address = row*7+col
            cmds.append(command(f'c{address}', 7, 32+address))
    return cmds


def matrix(a, b):
    replies = run(matrix_commands(a, b))
    n = len(a)
    if not (replies['execute'] >> 58) & 1:
        raise RuntimeError('FPGA did not mark its result valid.')
    actual = [[signed(replies[f'c{row*7+col}'], 35) for col in range(n)] for row in range(n)]
    expected = [[sum(a[row][k]*b[k][col] for k in range(n)) for col in range(n)] for row in range(n)]
    print('FPGA result C:')
    for row in actual:
        print(' '.join(f'{v:14d}' for v in row))
    print('Expected C:')
    for row in expected:
        print(' '.join(f'{v:14d}' for v in row))
    ok = actual == expected
    print('CHECK: MATCH' if ok else 'CHECK: MISMATCH')
    return ok


def ask_matrix(label, n):
    print(f'Enter {label}, one row at a time; {n} decimal integers separated by spaces.')
    rows = []
    for i in range(n):
        row = [int(x) for x in input(f'{label} row {i+1}: ').split()]
        if len(row) != n:
            raise ValueError(f'Expected {n} numbers.')
        rows.append(row)
    return rows


def menu():
    print('DE0-Nano interactive arithmetic. Program board_interactive.sof first.')
    print('KEY0 clears operands/results. Do not press it during a transaction.')
    while True:
        try:
            op = input('\nOperation [mul/div/matrix/quit]: ').strip().lower()
            if op in ('quit', 'q', 'exit'):
                return
            if op in ('mul', 'div'):
                width = int(input('Width [8/16/32/64/128]: '))
                mode = input('Mode [signed/unsigned]: ').strip().lower()
                if mode not in ('signed', 'unsigned'):
                    raise ValueError('Enter signed or unsigned.')
                a, b = int(input('A (decimal): ')), int(input('B (decimal): '))
                integer(op, width, mode == 'signed', a, b)
            elif op == 'matrix':
                n = int(input('Size [3/5/7]: '))
                if n not in (3, 5, 7):
                    raise ValueError('Size must be 3, 5 or 7.')
                matrix(ask_matrix('A', n), ask_matrix('B', n))
            else:
                print('Choose mul, div, matrix or quit.')
        except (ValueError, RuntimeError, OSError, subprocess.TimeoutExpired) as exc:
            print(f'ERROR: {exc}')
        except (EOFError, KeyboardInterrupt):
            print('\nStopped. If a transaction was interrupted, press/release KEY0 before restarting.')
            return


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='operation')
    for op in ('mul', 'div'):
        p = sub.add_parser(op)
        p.add_argument('--width', type=int, choices=WIDTHS, default=16)
        p.add_argument('--unsigned', action='store_true')
        p.add_argument('a', type=int)
        p.add_argument('b', type=int)
    p = sub.add_parser('matrix')
    p.add_argument('file', help='JSON object with A and B arrays')
    args = parser.parse_args()
    try:
        if args.operation in ('mul', 'div'):
            return 0 if integer(args.operation, args.width, not args.unsigned, args.a, args.b) else 1
        if args.operation == 'matrix':
            content = json.loads(Path(args.file).read_text())
            return 0 if matrix(content['A'], content['B']) else 1
        menu()
        return 0
    except (ValueError, KeyError, RuntimeError, OSError, subprocess.TimeoutExpired) as exc:
        parser.exit(1, f'ERROR: {exc}\n')


if __name__ == '__main__':
    raise SystemExit(main())

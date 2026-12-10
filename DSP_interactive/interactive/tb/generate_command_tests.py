#!/usr/bin/env python3
"""Exercise the actual host packet encoder against RTL, with independent expectations."""
import importlib.util
from pathlib import Path
import random
ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('dsp_cli', ROOT/'interactive/host/dsp_cli.py')
cli = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cli)
lines=[]
ERR=1<<61
FLAGS=(1<<61)|(1<<60)|(1<<59)|(1<<58)
DATA=(1<<35)-1

def add(cmd, expected=0, mask=ERR):
    tag,bits=cmd.split()
    lines.append(f'{int(bits,2):016x} {expected:016x} {mask:016x}')

# All original integer vectors through host commands; skip invalid ranges only
# because vector files store bit patterns, decoded here to the selected mode.
for row in (ROOT/'tb/integer_vectors.txt').read_text().splitlines():
    sel,mode,aa,bb,ep,eq,er,edz,eov=[int(x,16) for x in row.split()]
    width=cli.WIDTHS[sel]
    a=cli.signed(aa,width) if mode else aa&((1<<width)-1)
    b=cli.signed(bb,width) if mode else bb&((1<<width)-1)
    for op in ('mul','div'):
        cmds=cli.integer_commands(op,width,mode,a,b)
        for cmd in cmds:
            tag=cmd.split()[0]
            if tag=='execute':
                flags=1<<58
                if op=='div': flags|=edz<<60|eov<<59
                add(cmd,flags,FLAGS)
            elif tag.startswith('r'):
                i=int(tag[1:])
                value=(ep>>(32*i)) if op=='mul' else ((eq>>(32*i)) if i<4 else (er>>(32*(i-4))))
                add(cmd,value&cli.MASK32,ERR|DATA)
            else: add(cmd)
# Random, dense signed matrices, plus extreme-value accumulation.
rng=random.Random(901)
for n in (3,5,7):
    for case in range(4):
        a=[[rng.randrange(-100,101) for _ in range(n)] for _ in range(n)]
        b=[[rng.randrange(-100,101) for _ in range(n)] for _ in range(n)]
        if case==3:
            a=[[-32768]*n for _ in range(n)]
            b=[[-32768 if col%2==0 else 32767 for col in range(n)] for _ in range(n)]
        c=[[sum(a[r][k]*b[k][col] for k in range(n)) for col in range(n)] for r in range(n)]
        for cmd in cli.matrix_commands(a,b):
            tag=cmd.split()[0]
            if tag=='execute': add(cmd,1<<58,FLAGS)
            elif tag.startswith('c') and tag!='clear' and tag!='config':
                r,col=divmod(int(tag[1:]),7)
                add(cmd,c[r][col]&DATA,ERR|DATA)
            else: add(cmd)
# Protocol rejection: bad op, bad register, missing matrix data, bad address,
# read before calculation, invalid selected widths/sizes; then recovery.
add(cli.command('clear',8))
for op,adr in ((15,0),(1,9),(4,49),(5,255),(6,0),(7,0)):
    add(cli.command('invalid',op,adr),ERR,ERR)
for width in (5,6,7):
    add(cli.command('config',1,8,width))
    add(cli.command('mul',2),ERR,FLAGS)
    add(cli.command('div',3),ERR,FLAGS)
add(cli.command('config',1,8,3<<4))
add(cli.command('matrix',6),ERR,ERR)
add(cli.command('clear',8))
add(cli.command('hello',0),1,ERR|DATA)
out=ROOT/'interactive/tb/command_vectors.txt'
out.write_text('\n'.join(lines)+'\n')
print(f'Generated {len(lines)} mailbox transactions: all original integer vectors and 12 dense/edge matrix cases')

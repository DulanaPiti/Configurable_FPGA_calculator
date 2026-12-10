#!/usr/bin/env python3
"""Independent Python integer golden models. Test-only built-in arithmetic."""
import random
from pathlib import Path
rng=random.Random(492)
p=Path(__file__).resolve().parents[1]/'tb'
mask128=(1<<128)-1
count=0
with (p/'integer_vectors.txt').open('w') as f:
 for sel,n in enumerate((8,16,32,64,128)):
  mask=(1<<n)-1
  values=[0,1,2,mask,mask-1,1<<(n-1),(1<<(n-1))-1]
  pairs=[(a,b) for a in values for b in values]+[(rng.getrandbits(n),rng.getrandbits(n)) for _ in range(100)]
  for sm in (0,1):
   for a,b in pairs:
    aa=a-(1<<n) if sm and a>>(n-1) else a
    bb=b-(1<<n) if sm and b>>(n-1) else b
    prod=(aa*bb)&((1<<256)-1)
    dz=int(bb==0);ov=int(sm and aa==-(1<<(n-1)) and bb==-1)
    if dz:q=mask;r=a
    else:
     q=abs(aa)//abs(bb)
     if (aa<0) != (bb<0):q=-q
     r=aa-q*bb
     q&=mask;r&=mask
    if sm:
     if q>>(n-1):q-=1<<n
     if r>>(n-1):r-=1<<n
    # Inject irrelevant upper bits for narrow operand widths.
    ai=a|(rng.getrandbits(128-n)<<n);bi=b|(rng.getrandbits(128-n)<<n)
    f.write(f'{sel:x} {sm:x} {ai:032x} {bi:032x} {prod:064x} {q&mask128:032x} {r&mask128:032x} {dz:x} {ov:x}\n');count+=1
with (p/'matrix_vectors.txt').open('w') as f:
 for n in (3,5,7):
  for case in range(12):
   a=[rng.randint(-32768,32767) for _ in range(49)]
   b=[rng.randint(-32768,32767) for _ in range(49)]
   if case==0:b=[int(i//7==i%7) for i in range(49)]
   if case==1:a=[-32768]*49;b=[-32768]*49
   if case==2:a=[32767]*49;b=[-32768]*49
   if case==3:a=[0]*49
   c=[sum(a[r*7+k]*b[k*7+s] for k in range(n)) if r<n and s<n else 0 for r in range(7) for s in range(7)]
   f.write(f'{n}\n')
   for arr,bits in ((a,16),(b,16),(c,35)):
    f.write(' '.join(f'{v&((1<<bits)-1):x}' for v in arr)+'\n')
print(f'Generated {count} integer cases and 36 matrix cases')

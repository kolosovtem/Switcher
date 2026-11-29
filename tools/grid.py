import sys, os, itertools; sys.path.insert(0, os.path.dirname(__file__)); import eval as E
from eval import *
def decide2(sL, L, O, p):
    sO = conv(sL, L)
    wl, wo = sL.lower().replace('ё','е'), sO.lower().replace('ё','е')
    if len(wl) < 2: return False
    zL, zO = M[L][0].get(wl), M[O][0].get(wo)
    if zL is not None and zO is not None: return zO - zL >= p['margin']
    if zL is not None: return False
    lL, lO = lp(wl, L), lp(wo, O)
    if zO is not None:
        if len(wl) == 2: return zO >= 5.0 and lL < -5.5
        return zO >= p['zt'] or lL < p['tL1'] or lO - lL > p['d1']
    if len(wl) < 3: return False
    return lO - lL > p['d2'] and lL < p['tL2']
E.decide = decide2
if __name__ != "__main__": raise SystemExit
best = None
for margin, zt, tL1, d1, d2, tL2 in itertools.product([2.5], [3.5, 4.0, 4.5], [-6.0, -5.5], [1.0, 1.5], [2.0, 3.0], [-6.0, -5.5]):
    p = dict(margin=margin, zt=zt, tL1=tL1, d1=d1, d2=d2, tL2=tL2)
    r = run(p)
    cost = sum(5*(a+b) + c + d for a, b, c, d in r.values())
    if best is None or cost < best[0]: best = (cost, p, r)
print(best)

BEST = dict(margin=2.5, zt=4.5, tL1=-5.5, d1=1.0, d2=2.0, tL2=-5.5)

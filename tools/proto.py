import math, random, os
from collections import defaultdict
R = os.path.join(os.path.dirname(__file__), '..', 'Sources', 'SwitcherCore', 'Resources')
EN = "qwertyuiop[]asdfghjkl;'zxcvbnm,.`"
RU = "йцукенгшщзхъфывапролджэячсмитьбюё"
en2ru = dict(zip(EN, RU)); ru2en = dict(zip(RU, EN))
def load(lang):
    words = {}
    for line in open(f'{R}/words_{lang}.txt'):
        w, z = line.rstrip('\n').split('\t'); words[w] = int(z)/10
    tri = {}; bi = defaultdict(float); V = 0
    for line in open(f'{R}/trigrams_{lang}.txt'):
        t, n = line.rstrip('\n').split('\t')
        if t == '#V': V = int(n); continue
        tri[t] = float(n); bi[t[:2]] += float(n)
    return words, tri, bi, V
M = {l: load(l) for l in ('ru', 'en')}
def lp(s, lang):
    words, tri, bi, V = M[lang]
    s2 = '^^' + s.replace('-', '') + '$'; tot = 0
    for i in range(len(s2) - 2):
        tot += math.log2((tri.get(s2[i:i+3], 0) + 1) / (bi.get(s2[i:i+2], 0) + V))
    return tot / (len(s2) - 2)
def value(s, lang):
    s = s.lower().replace('ё', 'е')
    z = M[lang][0].get(s)
    if z is not None: return z
    return PSEUDO(lp(s, lang))
A, B = 1.0, 0.25
def PSEUDO(l): return max(-3.0, A + B*0 + (l + 6) * 0.6)  # placeholder
def conv(s, src):
    m = en2ru if src == 'en' else ru2en
    return ''.join(m.get(ch, ch) for ch in s)

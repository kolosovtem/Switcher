import sys, os, re; sys.path.insert(0, os.path.dirname(__file__)); from proto import *
from wordfreq import top_n_list
P = dict(margin=1.5, tL1=-6.0, d1=1.5, d2=3.0, tL2=-6.5, minlen_unknown=3)
def decide(sL, L, O, p=P):
    sO = conv(sL, L)
    wl, wo = sL.lower().replace('ё','е'), sO.lower().replace('ё','е')
    zL, zO = M[L][0].get(wl), M[O][0].get(wo)
    if zL is not None and zO is not None: return zO - zL >= p['margin']
    if zL is not None: return False
    lL, lO = lp(wl, L), lp(wo, O)
    if zO is not None:
        return lL < p['tL1'] or lO - lL > p['d1']
    if len(wl) < p['minlen_unknown']: return False
    return lO - lL > p['d2'] and lL < p['tL2']
rx = {'ru': re.compile('^[а-я]+$'), 'en': re.compile('^[a-z]+$')}
def sets():
    out = {}
    for L, O in (('ru','en'),('en','ru')):
        top = [w for w in top_n_list(L, 60000) if rx[L].match(w)]
        rare = [w for w in top_n_list(L, 150000)[80000:] if rx[L].match(w) and w not in M[L][0]][:8000]
        out[L] = (top, rare)
    return out
S = sets()
def run(p=P, verbose=False):
    res = {}
    for L, O in (('ru','en'),('en','ru')):
        top, rare = S[L]
        m = en2ru if L=='en' else ru2en
        # FP: верное слово в верной раскладке переключено
        fp_top = [w for w in top if decide(w, L, O, p)]
        fp_rare = [w for w in rare if decide(w, L, O, p)]
        # recall: слово языка O набрано в раскладке L
        topO, rareO = S[O]
        mo = en2ru if O=='en' else ru2en
        miss_top = [w for w in topO if not decide(conv(w, O), L, O, p)]
        miss_rare = [w for w in rareO if not decide(conv(w, O), L, O, p)]
        res[L] = (len(fp_top)/len(top), len(fp_rare)/len(rare), len(miss_top)/len(topO), len(miss_rare)/len(rareO))
        if verbose:
            print(L, 'FP top', fp_top[:25]); print(L, 'FP rare', fp_rare[:25])
            print(L, 'MISS top', miss_top[:25]); print(L,'MISS rare', miss_rare[:15])
    return res
if __name__ == '__main__':
    for k, v in run(verbose=True).items(): print(k, ['%.4f' % x for x in v])

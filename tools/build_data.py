#!/usr/bin/env python3
"""Генерирует словари и триграммные модели из wordfreq (CC BY-SA 4.0).
Запуск: pip install wordfreq && python3 tools/build_data.py"""
import math, re, os
from collections import Counter
from wordfreq import top_n_list, zipf_frequency

OUT = os.path.join(os.path.dirname(__file__), '..', 'Sources', 'SwitcherCore', 'Resources')
CFG = {
    'ru': dict(alpha='абвгдежзийклмнопрстуфхцчшщъыьэюя', re=re.compile(r'^[а-яё]+(-[а-яё]+)?$'), singles=set('авикосуя'), n=60000),
    'en': dict(alpha="abcdefghijklmnopqrstuvwxyz'", re=re.compile(r"^[a-z]+('[a-z]+)?$"), singles=set('ai'), n=60000),
}
def norm(w): return w.lower().replace('ё', 'е')

for lang, c in CFG.items():
    words = {}
    for rank, w in enumerate(top_n_list(lang, c['n'])):
        w = norm(w)
        if not c['re'].match(w) or w in words: continue
        if len(w) == 1 and w not in c['singles']: continue
        words[w] = zipf_frequency(w, lang)
    with open(os.path.join(OUT, f'words_{lang}.txt'), 'w') as f:
        for w, z in words.items(): f.write(f'{w}\t{int(round(z*10))}\n')
    # триграммы, взвешенные по частоте слов
    tri, bi = Counter(), Counter()
    for w, z in words.items():
        wt = 10 ** (z - 1)  # вес ~ частота
        s = '^^' + w.replace('-', '') + '$'
        for i in range(len(s) - 2):
            tri[s[i:i+3]] += wt; bi[s[i:i+2]] += wt
    V = len(c['alpha']) + 1
    with open(os.path.join(OUT, f'trigrams_{lang}.txt'), 'w') as f:
        f.write(f'#V\t{V}\n')
        for t, n in tri.items():
            if n >= 1.0: f.write(f'{t}\t{n:.1f}\n')
    print(lang, len(words), 'words', len(tri), 'trigrams')

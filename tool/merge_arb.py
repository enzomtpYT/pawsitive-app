#!/usr/bin/env python3
"""Merge lib/l10n/fragments/*_{en,fr}.json into lib/l10n/app_{en,fr}.arb.

Fragments are plain ARB-style JSON objects (keys + optional "@key" metadata).
Run from App/: python3 tool/merge_arb.py
"""
import glob, json, os

root = os.path.join(os.path.dirname(__file__), '..', 'lib', 'l10n')
for lang in ('en', 'fr'):
    arb_path = os.path.join(root, f'app_{lang}.arb')
    with open(arb_path, encoding='utf-8') as f:
        arb = json.load(f)
    for frag in sorted(glob.glob(os.path.join(root, 'fragments', f'*_{lang}.json'))):
        with open(frag, encoding='utf-8') as f:
            arb.update(json.load(f))
    with open(arb_path, 'w', encoding='utf-8') as f:
        json.dump(arb, f, ensure_ascii=False, indent=2)
        f.write('\n')
    print(lang, len(arb), 'entries')

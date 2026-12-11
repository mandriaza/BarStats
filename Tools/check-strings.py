#!/usr/bin/env python3
"""Confere se todo L("...") do código tem tradução em cada idioma e se os valores
(%d, %@, %.1f) batem com a chave. Uso: Tools/check-strings.py"""
import glob, os, re, sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
keys = set()
for f in glob.glob(os.path.join(root, "Sources", "*.swift")):
    if f.endswith("Localization.swift"):
        continue
    keys |= {m.group(1) for m in re.finditer(r'\bL\("((?:[^"\\]|\\.)*)"', open(f, encoding="utf-8").read())}
keys |= {"CPU", "GPU", "PRES"}  # rótulos da barra, usados com L(label)

spec = re.compile(r"%(?:\d+\$)?[-+ 0#]*\d*(?:\.\d+)?[@dfsl]+")
ok = True
for table in sorted(glob.glob(os.path.join(root, "Resources", "*.lproj", "Localizable.strings"))):
    lang = os.path.basename(os.path.dirname(table))
    entries = dict(re.findall(r'^"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";$', open(table, encoding="utf-8").read(), re.M))
    for k in sorted(keys - entries.keys()):
        print(f"{lang}: falta a tradução de: {k}"); ok = False
    for k in sorted(entries.keys() - keys):
        print(f"{lang}: chave sem uso: {k}"); ok = False
    for k, v in entries.items():
        if sorted(spec.findall(k.replace("%%", ""))) != sorted(spec.findall(v.replace("%%", ""))):
            print(f"{lang}: valores diferentes em: {k}"); ok = False
    print(f"{lang}: {len(entries)} textos")
sys.exit(0 if ok else 1)

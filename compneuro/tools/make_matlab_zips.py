#!/usr/bin/env python3
"""Rebuild starter/aN/aN_matlab.zip for every assignment from course.js.

Each zip holds an assignment's MATLAB starter, its helper functions and any
sample data, inside a folder named aN, so one download and one unzip give a
folder that runs. Rerun this whenever a starter .m file or sample data file
changes:

    python3 compneuro/tools/make_matlab_zips.py

The output is reproducible: files are sorted and every entry has the same
timestamp, so an unchanged starter gives a byte-identical zip.
"""
import pathlib, re, sys, zipfile

SITE = pathlib.Path(__file__).resolve().parent.parent
course = (SITE / 'course.js').read_text(encoding='utf-8')
STAMP = (2026, 1, 1, 0, 0, 0)
made = 0
blocks = re.split(r"(?=id: 'A\d+')", course)[1:]
if not blocks:
    sys.exit('no assignments found in course.js')
for block in blocks:
    aid = re.match(r"id: '(A\d+)'", block).group(1)
    sm = re.search(r"starter: \{(.*?)\}", block, re.S)
    if not sm:
        continue
    fm = re.search(r"files: \[([^\]]*)\]", sm.group(1))
    if not fm:
        sys.exit(f'{aid}: its starter has no files list')
    files, rest = re.findall(r'"([^"]+)"', fm.group(1)), sm.group(1)
    keep = [f for f in files if not f.endswith('.py')]
    listed = {pathlib.Path(f).name for f in keep if f.endswith('.m')}
    on_disk = {q.name for q in (SITE / 'starter' / aid.lower()).glob('*.m')}
    if listed != on_disk:
        sys.exit(f'{aid}: course.js and starter/{aid.lower()}/ list different .m files: {sorted(listed ^ on_disk)}')
    if not any(f.endswith('.m') for f in keep):
        continue
    folder = aid.lower()
    zm = re.search(r'zip: "([^"]+)"', rest)
    target = zm.group(1) if zm else f'starter/{folder}/{folder}_matlab.zip'
    if not zm:
        sys.exit(f'{aid}: add zip: "{target}" to its starter in course.js')
    out = SITE / target
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in sorted(keep, key=lambda f: (not f.endswith('_starter.m'), f)):
            info = zipfile.ZipInfo(f'{folder}/{pathlib.Path(f).name}', STAMP)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            info.create_system = 3
            z.writestr(info, (SITE / f).read_bytes())
    made += 1
    print(f'{target}: {len(keep)} files, {out.stat().st_size} bytes')
print(f'{made} zips')

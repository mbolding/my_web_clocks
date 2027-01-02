#!/usr/bin/env python3
"""Finds white dots in a rendered headset frame and compares each eye and colour with the CPU lens model.
Usage: check_pixels.py calibration.json scratch-folder"""
import os, re, struct, subprocess, sys, zlib
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def png(p):
    b = open(p, 'rb').read(); i = 8; d = b''
    while i < len(b):
        n, t = struct.unpack('>I4s', b[i:i+8])
        if t == b'IHDR': w, h, bd, ct = struct.unpack('>IIBB', b[i+8:i+18])
        if t == b'IDAT': d += b[i+8:i+8+n]
        i += n + 12
    ch = {2: 3, 6: 4}[ct]; raw = zlib.decompress(d); st = w * ch; out = []; prev = bytearray(st)
    for y in range(h):
        f = raw[y*(st+1)]; l = bytearray(raw[y*(st+1)+1:(y+1)*(st+1)])
        for x in range(st):
            a = l[x-ch] if x >= ch else 0; u = prev[x]; c = prev[x-ch] if x >= ch else 0
            if f == 1: l[x] = (l[x]+a) & 255
            elif f == 2: l[x] = (l[x]+u) & 255
            elif f == 3: l[x] = (l[x]+(a+u)//2) & 255
            elif f == 4:
                p_ = a+u-c; pa, pb, pc = abs(p_-a), abs(p_-u), abs(p_-c)
                l[x] = (l[x]+(a if pa <= pb and pa <= pc else u if pb <= pc else c)) & 255
        out.append(l); prev = l
    return w, h, ch, out
shot = os.path.join(sys.argv[2], 'mark.png')
o = subprocess.run([root + '/build/star-turret', '--shot', shot, '--calib', sys.argv[1], '--mark'], capture_output=True, text=True).stdout
w, h, ch, im = png(shot); worst = seen = 0
for m in re.finditer(r'mark eye (\d): red ([\d.-]+) ([\d.-]+) blue ([\d.-]+) ([\d.-]+)', o):
    for name, c, x, y in (('red', 0, float(m[2]), float(m[3])), ('blue', 2, float(m[4]), float(m[5]))):
        sx = sy = sw = 0
        for j in range(int(y)-9, int(y)+10):
            for i in range(int(x)-9, int(x)+10):
                v = (im[j][i*ch+c]/255)**2.2; v = v if v > 0.25 else 0
                sx += v*(i+.5); sy += v*(j+.5); sw += v
        d = ((sx/sw-x)**2+(sy/sw-y)**2)**.5 if sw else 99
        worst = max(worst, d); seen += 1
        print('eye %s %-4s expected %.1f %.1f  off by %.2f px' % (m[1], name, x, y, d))
ok = seen == 20 and worst < 1
print('%d checked, worst %.2f pixels' % (seen, worst), 'all good' if ok else 'FAILED'); sys.exit(not ok)

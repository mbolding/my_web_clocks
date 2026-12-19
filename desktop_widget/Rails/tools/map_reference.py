# map_reference.py: draws the game's land shapes (World.land) on the sea, the whole 1000 x 640
# map stage at twice the size, for a model to paint over, or as a mask to check a painting against.
# Usage: python3 tools/map_reference.py ref|mask out.png
import os,re,sys
from PIL import Image, ImageDraw
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'World.swift')).read()
i=src.index('static let land'); j=src.index('\n    ]\n',i)
body=src[i:j]
shapes=[]
for blk in re.findall(r'\[\((.*?)\)\]', body, re.S):
    pts=[tuple(map(float,p.split(','))) for p in re.findall(r'\((-?[\d.]+,\s*-?[\d.]+)', '('+blk+')')]
    if len(pts)>2: shapes.append(pts)
W,E,N,S=-168.,192.,78.,-50.
K=2  # scale
def P(lon,lat): return ((lon-W)/(E-W)*1000*K, (46+(N-lat)/(N-S)*540)*K)
def smooth(pts,steps=12):
    out=[]; n=len(pts)
    mid=lambda a,b:((a[0]+b[0])/2,(a[1]+b[1])/2)
    for k in range(n):
        a=mid(pts[k-1],pts[k]); c=pts[k]; b=mid(pts[k],pts[(k+1)%n])
        for s in range(steps):
            t=s/steps; u=1-t
            out.append((u*u*a[0]+2*u*t*c[0]+t*t*b[0], u*u*a[1]+2*u*t*c[1]+t*t*b[1]))
    return out
mode=sys.argv[1]
img=Image.new('RGB',(1000*K,640*K),(0x9F,0xD3,0xDE) if mode=='ref' else (0,0,0))
d=ImageDraw.Draw(img)
for s in shapes:
    poly=smooth([P(*p) for p in s])
    if mode=='ref': d.polygon(poly,fill=(0xEF,0xE3,0xBD),outline=(0x8a,0x6a,0x4a),width=4)
    else: d.polygon(poly,fill=(255,255,255))
img.save(sys.argv[2])
print(len(shapes))

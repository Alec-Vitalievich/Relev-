#!/usr/bin/env python3
"""Paints the rooms behind the dancer on the routine covers, straight into the asset catalog. The left half stays quiet for the title."""
import sys
from multiprocessing import Pool
import numpy as np
from canvas import *
W, H, FLOOR = 1200, 800, 668
SKY = 0xBFE0EE

def room(wall, floor, seed):
    s = Canvas(W, H, 1.25, seed, wall); s.wash(box(-20,-20,W+40,H+40), wall, wet=.16, grain=.09, edge=0)
    s.wash(box(-20,FLOOR,W+40,H), floor, wet=.24, grain=.12, edge=.1)
    for i, x in enumerate(np.linspace(-500,1700,18)): s.pen([[(600+(x-600)*.72,FLOOR+2),(x,H+10)]], tone(floor,-.45), 1.5, .6, .45)
    for y in (704,752): s.pen([[(-10,y),(600,y+3),(W+10,y)]], tone(floor,-.4), 1.1, .7, .25)
    s.wash(box(-20,FLOOR-34,W+40,34), mix_(wall,0xFFFFFF,.5), wob=.6, edge=.12); s.pen([[(-10,FLOOR-34),(W+10,FLOOR-33)],[(-10,FLOOR),(W+10,FLOOR+1)]], tone(wall,-.5), 1.8, .5, .6)
    return s
def mix_(a, b, t): return int(''.join('%02x' % int(255*v+.5) for v in mix(a,b,t)), 16)
def tone(v, d): return mix_(v, 0x4A1D16 if d < 0 else 0xFFF8EE, abs(d))
def arch(x, y, w, h): return [(x,y+h),(x,y+w*.5),(x,y,x+w/2,y),(x+w,y,x+w,y+w*.5),(x+w,y+h),(x,y+h)]
def window(s, x, y, w, h, sky, view, frame=0xFFF4EC):
    s.draw(arch(x-16,y-16,w+32,h+24), frame, SOFT, 2.4, edge=.15); p = arch(x,y,w,h); s.wash(p, sky, wet=.35, edge=.1)
    with s.clip(p): view(s, x, y, w, h)
    for i in (1/3, 2/3): s.pen([[(x+w*i,y+(w*.09)),(x+w*i,y+h)]], frame, 9, .1, 1, (0,0)); s.pen([[(x+w*i-5,y+w*.09),(x+w*i-5,y+h)],[(x+w*i+5,y+w*.09),(x+w*i+5,y+h)]], SOFT, 1.3, .5, .6, (0,0))
    for q in (w*.5, h*.62): s.pen([[(x,y+q),(x+w,y+q)]], frame, 9, .1, 1, (0,0)); s.pen([[(x,y+q-5),(x+w,y+q-5)],[(x,y+q+5),(x+w,y+q+5)]], SOFT, 1.3, .5, .6, (0,0))
    s.outline(p, SOFT, 2); s.draw(box(x-30,y+h+6,w+60,18,5), frame, SOFT, 2)
def petals(s, n, color=0xF3A6B8, x0=420):
    for _ in range(n):
        x, y = s.rng.uniform(x0,W), s.rng.uniform(20,H-40); a = s.rng.uniform(0,6.3); z = s.rng.uniform(8,13); s.leaf(x, y, z*1.7, a, mix_(color,0xFFFFFF,s.rng.uniform(0,.35)), tone(color,-.25))
def branch(s, pts, n, color=0xF4AABB):
    s.pen([pts], 0x7A5140, 9, .3, .95, (0,.8)); q = points(pts, 6)
    for i in np.linspace(.12,1,n):
        x, y = q[int(i*(len(q)-1))]; dx, dy = s.rng.normal(0,24,2)
        s.pen([[(x,y),(x+dx*.6,y+dy*.4,x+dx,y+dy)]], 0x7A5140, 2.4, .4, .8); s.flower(x+dx, y+dy, s.rng.uniform(14,23), color if s.rng.random() < .65 else 0xFAD3DA, turn=s.rng.uniform(0,2))
def garden(s, x, y, w, h):
    for _ in range(4): cx, cy = x+s.rng.uniform(0,w), y+s.rng.uniform(.1,.35)*h; s.wash([ellipse(cx+d,cy+abs(d)*.15,60,30) for d in (-24,0,24)], 0xFFFDF8, edge=.05, alpha=.8)
    s.wash([(x-10,y+h*.72),(x+w*.3,y+h*.55,x+w*.6,y+h*.68),(x+w*.8,y+h*.74,x+w+10,y+h*.62),(x+w+10,y+h+10),(x-10,y+h+10),(x-10,y+h*.72)], 0xB9D3A2, wet=.3)
    s.foliage(x+w*.2, y+h*.72, w*.7, h*.3, [0x9DBE86,0xB1CD97,0x86AB76], 90, 22); s.foliage(x+w*.8, y+h*.62, w*.6, h*.36, [0xF3B4C3,0xF9D3DB,0xEE9FB2], 110, 22)
def dusk(s, x, y, w, h):
    for i in range(24): t = i/23; c = mix_(0xA58CC8,0xE9A9C0,t*2) if t < .5 else mix_(0xE9A9C0,0xFBCDB4,t*2-1); s.wash(box(x-10,y+h*t-4,w+20,h*.08), c, wet=.2, edge=0, wob=2)
    s.wash(ellipse(x+w*.68,y+h*.27,46,46), 0xFFF3CF, edge=.1)
    for _ in range(9): a, b = x+s.rng.uniform(.05,.95)*w, y+s.rng.uniform(.05,.45)*h; s.wash(around(a,b,6,8,.35), 0xFFF6DC, wob=0, edge=0)
    s.foliage(x+w*.5, y+h*1.0, w*1.25, h*.42, [0x8A7BA8,0x7A6A9A,0x9D8AB5], 130, 24)
def curtain(s, x, w, h, color, k):
    q = [(x,0),(x+k*w,0),(x+k*w*.95,h*.35,x+k*w*.35,h*.62),(x+k*w*.42,h*.8,x+k*w*.6,h),(x,h),(x,0)]; s.draw(q, color, tone(color,-.5), 2.2, wet=.3)
    with s.clip(q):
        for i in np.linspace(.1,.95,8): s.pen([[(x+k*w*i,0),(x+k*w*i*.95,h*.35,x+k*w*.35*i,h*.62),(x+k*w*.42*i,h*.8,x+k*w*.62*i,h)]], tone(color,-.35), 1.8, .6, .55)
    s.draw(ellipse(x+k*w*.17,h*.625,w*.42,20), 0xF3DCA8, SOFT, 1.8)
def rail(s, x0, y):
    for x in (x0+90, 1110): s.draw(box(x-7,y,14,FLOOR-y+16), 0xD9AE88, SOFT, 1.8); s.draw(ellipse(x,FLOOR+16,56,14), 0xD9AE88, SOFT, 1.8)
    s.draw(box(x0,y-9,W-x0+40,18,9), 0xE2B892, SOFT, 2.2); s.hatch(box(x0,y-9,W-x0+40,18,9), SOFT, 8, .02, 1, .35)
def dumbbell(s, x, y, k, color):
    s.draw(box(x-26*k,y-5*k,52*k,10*k,4*k), 0x8B7488, INK, 1.5)
    for i in (-1,1): s.draw(box(x+i*27*k-9*k,y-17*k,18*k,34*k,7*k), color, tone(color,-.6), 1.8)
def plant(s, x, y, k):
    for i, a in enumerate(np.linspace(-2.7,-.45,9)): s.leaf(x+np.cos(a)*8*k, y-46*k, (88+22*(i%3))*k, a, [0x8DB07A,0xA3C28C,0x779C68][i%3])
    s.draw([(x-36*k,y-58*k),(x+36*k,y-58*k),(x+27*k,y),(x-27*k,y),(x-36*k,y-58*k)], 0xE9A48F, tone(0xE9A48F,-.6), 2)

def Barre():
    s = room(0xFBDDE3, 0xF1D3BE, 5)
    for x in (560,905): window(s, x, 110, 250, 440, SKY, garden)
    s.glow(700, 760, 520, 90, 0xFFF6E4, .5); s.glow(1040, 760, 420, 90, 0xFFF6E4, .5); rail(s, 500, 452)
    branch(s, [(1215,40),(1080,20,960,74),(880,104,820,70)], 17); petals(s, 26); return s
def Weights():
    s = room(0xFBE0DF, 0xEBCFC0, 8); window(s, 860, 80, 290, 380, SKY, garden)
    s.draw(box(520,352,270,18,4), 0xD9AE88, SOFT, 2); s.draw(box(520,480,270,18,4), 0xD9AE88, SOFT, 2)
    for x in (532,764): s.draw(box(x,330,13,FLOOR-316), 0xCFA07A, SOFT, 1.8)
    for x, c, k in ((590,0xEFA0B2,.95),(690,0xC3A7DB,1.05)): dumbbell(s, x, 334, k, c)
    for x, c, k in ((596,0x9CC9B8,1.1),(706,0xEFA0B2,1.2)): dumbbell(s, x, 459, k, c)
    for x, c in ((575,0xC3A7DB),(637,0xF2B0BE),(699,0xA9CDBF)):
        s.draw(box(x,560,46,118,20), c, tone(c,-.6), 2); s.outline(ellipse(x+23,574,38,26), tone(c,-.6), 1.6); s.outline(ellipse(x+23,574,18,12), tone(c,-.6), 1.4)
    b = ellipse(1110,630,170,164); s.draw(b, 0xF2B3C0, tone(0xF2B3C0,-.6), 2.4, wet=.3); s.glow(1080,596,70,50,0xFFF6F0,.7)
    s.pen([[(1034,600),(1110,560,1186,600)],[(1028,640),(1110,600,1192,640)]], tone(0xF2B3C0,-.4), 1.5, .6, .5)
    plant(s, 835, 676, 1.0); petals(s, 12); return s
def Studio():
    s = room(0xF6D9E8, 0xE4C6CF, 11); window(s, 640, 96, 400, 480, 0xB9A0D2, dusk)
    curtain(s, 1215, 210, FLOOR+6, 0xD98CA8, -1)
    q = [(400,20),(620,96,840,34),(1040,-10,1210,60)]; s.pen([q], 0x8A6A78, 2, .4, .9, (0,0)); d = points(q, 4)
    for i, t in enumerate(np.linspace(.03,.95,15)):
        x, y = d[int(t*(len(d)-1))]; s.glow(x, y+13, 70, 70, 0xFFEFC2, .55); s.draw(ellipse(x,y+13,14,18), 0xFFF1C4, 0xB98A4A, 1.4)
    s.draw([(516,592),(604,592),(592,676),(528,676),(516,592)], 0xC3B0DD, tone(0xC3B0DD,-.6), 2)
    for i, a in enumerate(np.linspace(-2.5,-.6,7)): r = 70+18*(i%2); x, y = 560+np.cos(a)*r, 592+np.sin(a)*r; s.pen([[(560,594),(560+np.cos(a)*r*.4,592+np.sin(a)*r*.7,x,y)]], 0x7E9A6C, 3, .3, .9); s.flower(x, y, 25, [0xF2A3B8,0xFAD6DC,0xCDB2E4][i%3], turn=a)
    petals(s, 22, 0xF0A9C4); return s
def paint(name):
    s = globals()[name](); a = np.clip(s.px[..., :3], 0, 1); out = ART.parent/f'Assets.xcassets/{name}.imageset'
    Image.fromarray((a*255+.5).astype('uint8')).save(out/f'{name}.jpg', quality=88, subsampling=0); return name
if __name__ == '__main__':
    with Pool(3) as p: print(p.map(paint, sys.argv[1:] or ['Barre','Weights','Studio']))

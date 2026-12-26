"""The same pencil and watercolour as the buddies, for rooms and furniture.

Everything is drawn in one scale: a room is 2000 units wide and a buddy 400. A shape drawn with `dye`
goes on a second, grey layer too, so that the app can give it another colour."""
import cairo, numpy as np, cv2
from contextlib import contextmanager
from pathlib import Path as File
from PIL import Image
from brush import _noise, path, points, ellipse, shift, rgb, mix
ART = File(__file__).resolve().parents[2]/'Artwork'
INK, SOFT = 0x4A2C22, 0x7A5140

def ramp(color, g):
    """The colour a grey stands for. The app does the same sum."""
    c = rgb(color); dark = c*.18+rgb(0x4A1D16)*.82; light = c*.35+rgb(0xFFF8EE)*.65; g = g[..., None]
    return np.where(g < .5, dark+(c-dark)*g*2, c+(light-c)*(g-.5)*2)
def box(x, y, w, h, r=0):
    """A rectangle from its top left corner, with rounded corners."""
    if not r: return [(x,y),(x+w,y),(x+w,y+h),(x,y+h),(x,y)]
    r = min(r, w/2, h/2)
    return [(x+r,y),(x+w-r,y),(x+w,y,x+w,y+r),(x+w,y+h-r),(x+w,y+h,x+w-r,y+h),(x+r,y+h),(x,y+h,x,y+h-r),(x,y+r),(x,y,x+r,y)]
def poly(*p): return list(p)+[p[0]]
def around(x, y, r, n, inner=1, turn=-np.pi/2):
    return [(x+np.cos(a)*(r if i % 2 == 0 else r*inner), y+np.sin(a)*(r if i % 2 == 0 else r*inner)) for i, a in enumerate(np.linspace(turn, turn+2*np.pi, n+1))]

class Canvas:
    def __init__(self, w, h, s=2, seed=7, back=None):
        self.w, self.h, self.s = w, h, s; pw, ph = int(w*s), int(h*s); self.pw, self.ph = pw, ph
        self.rng = np.random.default_rng(seed); k = max(1, s/1.5)
        g = .55*_noise(seed, 1.5*k, pw, ph)+.45*_noise(seed+1, 3*k, pw, ph); self.tooth = np.clip((g-g.mean())/(g.std()*3.2)+.5, 0, 1)
        b = .62*_noise(seed+2, max(60, min(w,h)*.3)*s, pw, ph)+.28*_noise(seed+3, max(24, min(w,h)*.09)*s, pw, ph)+.10*_noise(seed+6, 14*s, pw, ph); self.bloom = np.clip((b-b.mean())/(b.std()*3.4)+.5, 0, 1)
        self.wx = (_noise(seed+4, 22*s, pw, ph)-.5)*2; self.wy = (_noise(seed+5, 22*s, pw, ph)-.5)*2
        self.px = np.zeros((ph, pw, 4), 'float32'); self.grey = np.zeros((ph, pw, 2), 'float32'); self.dyed = False; self._clip = None
        if back is not None: self.px[...] = np.append(rgb(back), 1)
    # ----- a mask covers only the part of the paper it needs
    def _mask(self, xy, pad, draw):
        x0, y0 = np.floor((np.min(xy, 0)-pad)*self.s).astype(int); x1, y1 = np.ceil((np.max(xy, 0)+pad)*self.s).astype(int)
        x0, y0, x1, y1 = max(0,x0), max(0,y0), min(self.pw,x1), min(self.ph,y1)
        if x1 <= x0 or y1 <= y0: return None
        sf = cairo.ImageSurface(cairo.FORMAT_A8, int(x1-x0), int(y1-y0)); c = cairo.Context(sf); c.translate(-x0, -y0); c.scale(self.s, self.s)
        c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND); draw(c); sf.flush()
        m = np.ndarray((y1-y0, sf.get_stride()), 'uint8', sf.get_data())[:, :x1-x0].astype('float32')/255
        return m, (slice(y0,y1), slice(x0,x1))
    def shape(self, *ps, wob=1.2):
        def d(c):
            for p in ps: path(c, p); c.close_path()
            c.fill()
        got = self._mask(np.concatenate([points(p, 8) for p in ps]), 8+wob*2, d)
        if got is None or not wob: return got
        m, r = got; yy, xx = np.mgrid[0:m.shape[0], 0:m.shape[1]].astype('float32')
        return cv2.remap(m, xx+self.wx[r]*wob*self.s, yy+self.wy[r]*wob*self.s, cv2.INTER_LINEAR), r
    @contextmanager
    def clip(self, *ps, wob=1.2):
        m, r = self.shape(*ps, wob=wob); full = np.zeros((self.ph, self.pw), 'float32'); full[r] = m
        old = self._clip; self._clip = full if old is None else full*old
        yield self
        self._clip = old
    def _lay(self, color, grey, a, r):
        if self._clip is not None: a = a*self._clip[r]
        a = np.clip(a, 0, 1)[..., None]; px = self.px[r]
        px[..., :3] = color*a+px[..., :3]*(1-a); px[..., 3:] = a+px[..., 3:]*(1-a); g = self.grey[r]
        if grey is None: g *= 1-a
        else:
            self.dyed = True; grey = np.broadcast_to(np.asarray(grey, 'float32'), a.shape[:2])[..., None]
            g[..., :1] = grey*a+g[..., :1]*(1-a); g[..., 1:] = a+g[..., 1:]*(1-a)
    # ----- paint. `dye` is a grey, 0.5 for the colour itself
    def wash(self, p, color, dye=None, wet=.2, grain=.12, edge=.2, wob=1.2, alpha=1, fade=None):
        got = self.shape(*(p if isinstance(p[0], list) else [p]), wob=wob)
        if got is None: return
        m, r = got; soft = cv2.GaussianBlur(m, (0,0), 4*self.s); rim = np.clip((1-soft)*2-.05, 0, 1)*m
        t = (self.bloom[r]-.5)*2*wet; u = (self.tooth[r]-.5)*2*grain; dark = 1-(np.clip(t,0,1)*.20+u*.32+rim*edge)       # More pigment is a little darker, less lets the paper through.
        if fade is not None:                                    # from full strength at y0 to nothing at y1
            y = np.arange(r[0].start, r[0].stop)/self.s; m = m*np.clip((y-fade[1])/(fade[0]-fade[1]), 0, 1)[:, None].astype('float32')
        if dye is None:
            base = rgb(color); self._lay(np.clip(base*dark[..., None]+np.clip(-t,0,1)[..., None]*.55*(np.array((1,.985,.95),'float32')-base), 0, 1), None, m*alpha, r)
        else:
            g = np.clip(dye*dark+np.clip(-t,0,1)*.2, 0, 1); self._lay(ramp(color, g), g, m*alpha, r)
    def pen(self, lines, color=INK, width=2, rough=.45, alpha=.9, taper=(.2,.2), jitter=.4, dye=None, step=4):
        """Pencil strokes. `dye` gives a grey for lines on a part that can be recoloured."""
        if not lines: return
        if not isinstance(lines[0], (list, np.ndarray)): lines = [lines]
        pts = [points(q, step) if isinstance(q, list) else q for q in lines]; rand = self.rng
        def d(c):
            for q in pts:
                n = len(q); w0 = width*rand.uniform(.8,1.2); drift = np.cumsum(rand.normal(0, jitter*.25, (n,2)), 0); drift -= np.linspace(0,1,n)[:, None]*drift[-1]
                q = q+drift; press = np.convolve(rand.random(n+8), np.ones(9)/9, 'valid')
                for i in range(n-1):
                    t = i/max(1,n-1); k = min(1, .22+t/taper[0] if taper[0] else 1, .22+(1-t)/taper[1] if taper[1] else 1)
                    c.set_line_width(max(.3, w0*k*(.72+.56*press[i]))); c.move_to(*q[i]); c.line_to(*q[i+1]); c.stroke()
        got = self._mask(np.concatenate(pts), width+6, d)
        if got is None: return
        m, r = got; g = np.clip((self.tooth[r]-rough*.62)*5+.5, 0, 1); a = m*alpha*(1-rough+rough*g)
        if dye is None: self._lay(rgb(color), None, a, r)
        else: self._lay(ramp(color, np.full(m.shape, dye, 'float32')), dye, a, r)
    def outline(self, p, color=INK, width=2, passes=2, rough=.45, alpha=.92, close=True, dye=None):
        q = p+[p[0][:2]] if close and tuple(p[-1][-2:]) != tuple(p[0][:2]) else p
        for i in range(passes): self.pen([shift(q, *(self.rng.normal(0,.6,2) if i else (0,0)))], color, width*(1 if not i else .55), rough, alpha*(1 if not i else .6), (0,0), .5, dye)
    def draw(self, p, color, line=INK, width=2, dye=None, **k):
        """A filled shape with its pencil line."""
        self.wash(p, color, dye, **k)
        for q in (p if isinstance(p[0], list) else [p]): self.outline(q, color if dye is not None and line == INK else line, width, dye=.1 if dye is not None and line == INK else None)
    def glow(self, x, y, w, h, color, strength, dye=None, turn=0):
        got = self._mask(np.array([(x-w*.6,y-h*.6),(x+w*.6,y+h*.6)]) if not turn else np.array([(x-max(w,h)*.6,)*1+(y-max(w,h)*.6,),(x+max(w,h)*.6,y+max(w,h)*.6)]), 2, lambda c: None)
        if got is None: return
        _, r = got; yy, xx = np.mgrid[r].astype('float32')/self.s; c, s = np.cos(turn), np.sin(turn); dx, dy = xx-x, yy-y
        d = np.sqrt(((dx*c+dy*s)/(w/2))**2+((-dx*s+dy*c)/(h/2))**2); a = np.clip(1.15-d,0,1)**1.3*strength*(.62+.76*self.tooth[r])
        if dye is None: self._lay(rgb(color), None, a, r)
        else: self._lay(ramp(color, np.full(a.shape, dye, 'float32')), dye, a, r)
    def hatch(self, p, color=INK, gap=9, angle=.0, width=1.3, alpha=.4, rough=.7, dye=None, wavy=2):
        """Pencil lines across a shape, for wood grain, cloth and shade."""
        xy = points(p, 8); lo, hi = xy.min(0), xy.max(0); mid = (lo+hi)/2; R = np.hypot(*(hi-lo))/2+4; c, s = np.cos(angle), np.sin(angle); lines = []
        for o in np.arange(-R, R, gap):
            o += self.rng.normal(0, gap*.2); u0, u1 = sorted(self.rng.uniform(-R, R, 2)); u0 -= R*.35; u1 += R*.35; n = max(3, int((u1-u0)/14)); u = np.linspace(u0, u1, n)
            v = o+np.cumsum(self.rng.normal(0, wavy*.3, n))*.6; lines.append(np.stack([mid[0]+u*c-v*s, mid[1]+u*s+v*c], 1))
        with self.clip(p): self.pen(lines, color, width, rough, alpha, dye=dye)
    def flower(self, x, y, r, color=0xF2A9B8, heart=0xE9B64C, n=5, turn=0):
        for i in range(n):
            a = turn+i*2*np.pi/n; self.wash(ellipse(x+np.cos(a)*r*.55, y+np.sin(a)*r*.55, r*.98, r*.72, a), color, edge=.35, wob=.5)
            self.pen([[(x+np.cos(a)*r*.2,y+np.sin(a)*r*.2),(x+np.cos(a)*r*.7,y+np.sin(a)*r*.7)]], SOFT, .9, alpha=.5)
        self.wash(ellipse(x, y, r*.42), heart, wob=.3)
    def leaf(self, x, y, size, turn, color=0x7FA468, line=0x4E6B3C):
        c, s = np.cos(turn), np.sin(turn); P = lambda u, v: (x+(u*c-v*s)*size, y+(u*s+v*c)*size)
        q = [P(0,0),(*P(.45,-.42),*P(1,0)),(*P(.45,.42),*P(0,0))]; self.wash(q, color, edge=.3, wob=.5); self.outline(q, line, 1.2, 1); self.pen([[P(0,0),P(.85,0)]], line, .9, alpha=.6)
    def foliage(self, x, y, w, h, colors, n=60, size=22):
        """Dabs of a full brush, for bushes and trees."""
        for i in range(n):
            a, q = self.rng.uniform(0,6.28), self.rng.uniform(0,1)**.6; t = i/n
            px, py = x+np.cos(a)*q*w/2, y+np.sin(a)*q*h/2; z = size*self.rng.uniform(.6,1.3)
            self.wash(ellipse(px, py, z*1.5, z, self.rng.uniform(-.8,.8)), colors[int(self.rng.integers(len(colors)))], wet=.3, edge=.25, alpha=.85, wob=1.6)
        for i in range(n//2):
            a, q = self.rng.uniform(0,6.28), self.rng.uniform(.2,1)**.6; px, py = x+np.cos(a)*q*w/2, y+np.sin(a)*q*h/2; z = size*.5
            self.pen([[(px-z,py),(px-z*.4,py-z*.9,px,py),(px+z*.4,py-z*.9,px+z,py)]], 0x4B5F3C, 1.3, .55, .6)
    def save(self, name, max_width=None, solid=False):
        out = ART/name; out.parent.mkdir(parents=True, exist_ok=True); a = self.px[..., 3:]; c = np.where(a > 1e-4, self.px[..., :3]/np.maximum(a,1e-4), 0)
        im = Image.fromarray((np.clip(np.concatenate([c,a],2),0,1)*255+.5).astype('uint8'), 'RGBA')
        if solid: im = im.convert('RGB')
        else:
            # 256 well-chosen colours look the same and take less than half the space.
            try: import imagequant; im = imagequant.quantize_pil_image(im, dithering_level=1.0, max_colors=256, min_quality=0, max_quality=100)
            except ImportError: print('Install imagequant for smaller pictures.')
        im.save(str(out)+'.png')
        if self.dyed:
            a = self.grey[..., 1:]; g = np.where(a > 1e-4, self.grey[..., :1]/np.maximum(a,1e-4), 0)
            Image.fromarray((np.clip(np.concatenate([g,a],2),0,1)*255+.5).astype('uint8'), 'LA').save(str(out)+'-tint.png')

"""A small pencil, crayon and watercolour engine. Shapes come from cairo, texture from numpy."""
import cairo, numpy as np, cv2
from math import hypot
W, H, S = 400, 480, 3
ROOM = 40        # Room above the head, for a bun

def _noise(seed, cells, w, h):
    r = np.random.default_rng(seed)
    n = r.random((max(2, int(h/cells)), max(2, int(w/cells)))).astype('float32')
    return cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC)

class Paper:
    def __init__(self, w=W, h=H, s=S, seed=7):
        self.w, self.h, self.s = w, h, s
        pw, ph = w*s, h*s
        g = 0.55*_noise(seed, 1.6, pw, ph) + 0.45*_noise(seed+1, 3.4, pw, ph)
        self.tooth = np.clip((g-g.mean())/(g.std()*3.2)+0.5, 0, 1)        # fine grain
        b = 0.6*_noise(seed+2, 80, pw, ph) + 0.4*_noise(seed+3, 28, pw, ph)
        self.bloom = np.clip((b-b.mean())/(b.std()*3.4)+0.5, 0, 1)        # wide wash
        self.wx = (_noise(seed+4, 46, pw, ph)-0.5)*2
        self.wy = (_noise(seed+5, 46, pw, ph)-0.5)*2
PAPER = Paper()

def rgb(v):
    if isinstance(v, float): return np.full(3, v, 'float32')
    return np.array([v>>16&255, v>>8&255, v&255], 'float32')/255
def mix(a, b, t): return rgb(a)*(1-t)+rgb(b)*t

def path(ctx, p):
    ctx.move_to(*p[0])
    for q in p[1:]:
        if len(q) == 2: ctx.line_to(*q)
        elif len(q) == 4:
            x0, y0 = ctx.get_current_point(); a, b, x, y = q
            ctx.curve_to(x0+(a-x0)*2/3, y0+(b-y0)*2/3, x+(a-x)*2/3, y+(b-y)*2/3, x, y)
        else: ctx.curve_to(*q)

def ellipse(x, y, w, h=None, turn=0):
    h = h or w; k = .5523; a, b = w/2, h/2
    pts = [(a,0),(a,b*k,a*k,b,0,b),(-a*k,b,-a,b*k,-a,0),(-a,-b*k,-a*k,-b,0,-b),(a*k,-b,a,-b*k,a,0)]
    c, s = np.cos(turn), np.sin(turn)
    return [tuple(v for i in range(0, len(p), 2) for v in (x+p[i]*c-p[i+1]*s, y+p[i]*s+p[i+1]*c)) for p in pts]

def flip(p, cx=200): return [tuple(2*cx-v if i % 2 == 0 else v for i, v in enumerate(q)) for q in p]
def shift(p, dx, dy): return [tuple(v+(dx if i % 2 == 0 else dy) for i, v in enumerate(q)) for q in p]

def points(p, step=2.0):
    """Evenly spaced points along a path."""
    out = [np.array(p[0], float)]
    for q in p[1:]:
        a = out[-1]
        if len(q) == 2: ctrl = [a, np.array(q)]
        else: ctrl = [a]+[np.array(q[i:i+2]) for i in range(0, len(q), 2)]
        n = max(4, int(sum(hypot(*(ctrl[i+1]-ctrl[i])) for i in range(len(ctrl)-1))/step))
        for t in np.linspace(0, 1, n+1)[1:]:
            c = [v.astype(float) for v in ctrl]
            while len(c) > 1: c = [c[i]*(1-t)+c[i+1]*t for i in range(len(c)-1)]
            out.append(c[0])
    return np.array(out)

class Sheet:
    def __init__(self, paper=PAPER):
        self.p = paper; self.rng = np.random.default_rng(11)
        self.px = np.zeros((paper.h*paper.s, paper.w*paper.s, 4), 'float32')    # premultiplied
        self.clip = None
    def mask(self, draw):
        p = self.p
        sf = cairo.ImageSurface(cairo.FORMAT_A8, p.w*p.s, p.h*p.s); c = cairo.Context(sf)
        c.scale(p.s, p.s); c.translate(0, ROOM); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
        draw(c); sf.flush()
        return np.ndarray((p.h*p.s, sf.get_stride()), 'uint8', sf.get_data())[:, :p.w*p.s].astype('float32')/255
    def shape(self, *ps):
        def d(c):
            for p in ps: path(c, p); c.close_path()
            c.fill()
        return self.mask(d)
    def wobble(self, m, amount):
        p = self.p; yy, xx = np.mgrid[0:m.shape[0], 0:m.shape[1]].astype('float32')
        return cv2.remap(m, xx+p.wx*amount*p.s, yy+p.wy*amount*p.s, cv2.INTER_LINEAR)
    def lay(self, col, a):
        if self.clip is not None: a = a*self.clip
        a = np.clip(a, 0, 1)[..., None]
        col = np.asarray(col, 'float32')
        self.px[..., :3] = col*a + self.px[..., :3]*(1-a)
        self.px[..., 3:] = a + self.px[..., 3:]*(1-a)
    def wash(self, m, v, wet=.16, grain=.10, edge=.16, wob=1.2, alpha=1):
        """Watercolour: uneven pigment, darker where it pools at the edge."""
        if wob: m = self.wobble(m, wob)
        s = self.p.s; soft = cv2.GaussianBlur(m, (0, 0), 3.2*s)
        rim = np.clip((1-soft)*2-.05, 0, 1)*m
        t = (self.p.bloom-.5)*2*wet + (self.p.tooth-.5)*2*grain
        base = rgb(v) if isinstance(v, int) else np.asarray(v, 'float32')
        col = base[None, None]*(1-(np.clip(t, -1, 1)*.55+rim*edge)[..., None]) + np.clip(-t, 0, 1)[..., None]*.25*(1-base)
        self.lay(np.clip(col, 0, 1), m*alpha)
    def glow(self, x, y, w, h, v, strength, turn=0):
        """A soft rub of crayon, for cheeks and shading."""
        p = self.p; yy, xx = np.mgrid[0:p.h*p.s, 0:p.w*p.s].astype('float32')/p.s; yy -= ROOM
        c, s = np.cos(turn), np.sin(turn); dx, dy = xx-x, yy-y
        d = np.sqrt(((dx*c+dy*s)/(w/2))**2+((-dx*s+dy*c)/(h/2))**2)
        a = np.clip(1.15-d, 0, 1)**1.3*strength
        self.lay(rgb(v), a*(.62+.76*self.p.tooth))
    def strokes(self, lines, v, width, rough=.5, alpha=1, taper=(.25, .25), jitter=.35):
        """Pencil strokes. rough is how much paper shows through."""
        r = self.rng
        def d(c):
            for ln in lines:
                pts = points(ln) if isinstance(ln[0], (tuple, list)) else ln
                n = len(pts); w0 = width*r.uniform(.8, 1.2)
                drift = np.cumsum(r.normal(0, jitter*.18, (n, 2)), 0); drift -= np.linspace(0, 1, n)[:, None]*drift[-1]
                q = pts+drift; press = np.convolve(r.random(n+8), np.ones(9)/9, 'valid')
                for i in range(n-1):
                    t = i/max(1, n-1)
                    k = min(1, .22+t/taper[0] if taper[0] else 1, .22+(1-t)/taper[1] if taper[1] else 1)
                    c.set_line_width(max(.25, w0*k*(.72+.56*press[i]))); c.move_to(*q[i]); c.line_to(*q[i+1]); c.stroke()
        m = self.mask(d)
        g = np.clip((self.p.tooth-rough*.62)*5+.5, 0, 1)
        self.lay(rgb(v) if isinstance(v, (int, float)) else v, m*alpha*(1-rough+rough*g))
    def outline(self, p, v, width=1.8, passes=2, rough=.45, close=True, alpha=.95):
        q = p+[p[0][:2]] if close and tuple(p[-1][-2:]) != tuple(p[0][:2]) else p
        for i in range(passes):
            self.strokes([shift(q, *(self.rng.normal(0, .45, 2) if i else (0, 0)))], v, width*(1 if not i else .55), rough, alpha*(1 if not i else .6), taper=(0, 0), jitter=.5)
    def image(self):
        from PIL import Image
        a = self.px[..., 3:]; c = np.where(a > 1e-4, self.px[..., :3]/np.maximum(a, 1e-4), 0)
        return Image.fromarray((np.clip(np.concatenate([c, a], 2), 0, 1)*255+.5).astype('uint8'), 'RGBA')

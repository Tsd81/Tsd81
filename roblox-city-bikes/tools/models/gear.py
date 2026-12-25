"""Helmets and goggles. The head is a ball of radius 11 around (0, 0, 0); the face looks forward."""
from kit import *
import kit

def open_(o):
    group("body")
    loft([(13.2, 6.6, 5, 2.4, 20, 2.2, 0), (10, 9.4, 11, 5.4, 26, 2.2, 0), (4, 9, 13, 8.4, 6, 2.2, 0), (-3, 6, 13.6, 11.4, 0, 2.3, 0), (-9, 2.6, 12.2, 11.8, 0, 2.3, 0), (-13.6, 1.4, 7, 8, 0, 2.2, 0)], "body", 6, 28)
    for s in (-1, 1): loft([(4, 0, 1.6, 5.4, 0, 2.6, 0), (-1, -2, 1.9, 8.2, 0, 2.6, 0), (-6, -1, 1.7, 8.4, 0, 2.6, 0)], "body", 4, 16); kit.pieces[-1][0].location.x = s * 12.4 * S
    skin([[(14 * math.cos(a) * 1.0 - .4, 7.4 + 1.0 * abs(math.cos(a)), 13.8 * math.sin(a)) for a in np.linspace(-1.4, 1.4, 7)], [(14.6 * math.cos(a) - .4, 5.8 + 1.0 * abs(math.cos(a)), 14.1 * math.sin(a)) for a in np.linspace(-1.4, 1.4, 7)]], .8, "accent", 3, 2)

def visor(zone="glass", lift=0):
    skin([[(13.6 * math.cos(a) * (1.10 if k != 1 else 1.16) - .2, y, 13.4 * math.sin(a)) for a in np.linspace(-1.25, 1.25, 9)] for k, y in enumerate((6.6, 1.4, -3.2))], .8, zone, 3, 4)

def full(o):
    group("body")
    loft([(-14.4, 1.6, 6, 7, 0, 2.2, 0), (-11.4, 1.4, 11.4, 12.6, 0, 2.3, 0), (-4, 2, 14, 14.4, 0, 2.3, 0), (3, 1.8, 14, 14.0, 0, 2.3, 0), (9.4, 1.0, 11.8, 12.2, 0, 2.3, 0), (13.4, -.4, 7.6, 8.8, 0, 2.3, 0), (15, -1.6, 3.4, 5, 0, 2.2, 0)], "body", 5, 30)
    visor()
    loft([(11, -8, 9, 3.4, 0, 2.6, 0), (15.4, -7.4, 5.8, 3.0, 0, 2.6, 0), (17, -7, 2.6, 2, 0, 2.6, 0)], "body", 4, 20)
    for s in (-1, 1):
        skin([[(6, 14.6, s * 3.0), (-3, 17.0, s * 3.2), (-12, 12.6, s * 2.6)], [(6, 13.8, s * 5.8), (-3, 16.0, s * 6.2), (-12, 11.4, s * 5.2)]], .7, "accent", 4, 2)
        skin([[(4, -4, s * 14.4), (-4, -3, s * 14.8), (-11, -2, s * 12.2)], [(3, -8, s * 13.4), (-4, -7.4, s * 13.8), (-10, -6, s * 11.8)]], .7, "accent", 4, 2)
    box(-13.6, 10, 0, 6, 1.4, 12, -34, "accent", .5)

def cross(o, gog=True):
    group("body")
    loft([(-14.4, 2.4, 6, 7, 0, 2.2, 0), (-11.4, 2.2, 11.4, 12.2, 0, 2.3, 0), (-4, 2.8, 13.8, 13.8, 0, 2.3, 0), (3, 3.4, 13.6, 12.4, 0, 2.3, 0), (8.6, 6, 11, 8.4, 0, 2.3, 0), (11.4, 8, 7, 5, 0, 2.3, 0)], "body", 5, 28)
    # chin bar reaching forward
    for s in (-1, 1): tube([(-2, -6, s * 12.8), (6, -7.4, s * 12.0), (14, -8.4, s * 7.0), (18.6, -8.6, 0)], [4.4, 4.2, 3.7, 3.3], "body", 5, 14, flat=.62)
    for k in (-1, 0, 1): box(20.2, -8.4, k * 2.3, 1.2, 2.6, 1.3, 0, "dark", .3)
    # peak
    skin([[(5, 13.4, x * 9), (14, 15.4, x * 9.4), (25, 16.4 - abs(x) * 1.2, x * 7.4)] for x in (-1, -.4, .4, 1)], .9, "accent", 4, 3)
    for s in (-1, 1): skin([[(4, 13, s * 9), (15, 15, s * 9.6)], [(1, 8, s * 13.2), (6, 9, s * 12.8)]], .8, "accent", 4, 2)
    for s in (-1, 1): skin([[(-2, 6, s * 14), (-8, 7, s * 13.4), (-13, 7, s * 9.6)], [(-2, 1, s * 14.2), (-8, 1, s * 13.6), (-13, 2, s * 9.8)]], .7, "accent2", 4, 2)
    if gog: goggles(o)

def goggles(o):
    group("body")
    A = np.linspace(-1.02, 1.02, 9)
    ring = [(13.4 * math.cos(a) * 1.14, 6.6 + .4 * math.cos(3 * a), 13.0 * math.sin(a)) for a in A] + [(13.4 * math.cos(a) * 1.14, -2.4 + (1.6 if abs(a) < .2 else 0), 13.0 * math.sin(a)) for a in A[::-1]]
    ring.append(ring[0]); tube(ring, 1.5, "dark", 2, 8)
    skin([[(13.4 * math.cos(a) * 1.15, y, 13.0 * math.sin(a)) for a in A] for y in (6.4, 2.2, -1.6)], .6, "screen", 3, 3)
    tube([(13.6 * math.cos(a), 2.4, 14.6 * math.sin(a)) for a in np.linspace(1.0, 2 * math.pi - 1.0, 13)], 1.5, "accent2", 2, 6)

def mohawk(o):
    full(o)
    for k in range(9):
        a = math.radians(38 + k * 15); r = 16.0; f, y = math.cos(a) * r * 1.02 - .6, math.sin(a) * r + 1.6
        d = 9 - abs(k - 3.5) * .7
        cyl((f, y, 0), (f + math.cos(a + .25) * d, y + math.sin(a + .25) * d, 0), 2.4, "accent", r2=.35, sides=12)

def crown(o):
    full(o); n = 12
    lathe_ = [( (12.6 * math.cos(t), 12.4, 12.6 * math.sin(t)), (13.4 * math.cos(t), 15.6, 13.4 * math.sin(t)), (13.8 * math.cos(t), 21 if i % 2 else 16.6, 13.8 * math.sin(t))) for i, t in enumerate(np.linspace(0, 2 * math.pi, n * 2 + 1))]
    bm = bmesh.new(); V = [[bm.verts.new(v(p)) for p in r] for r in lathe_]
    for a, b in zip(V, V[1:]):
        for i in range(2): bm.faces.new((a[i], a[i+1], b[i+1], b[i]))
    ob = kit._obj(bm, "accent"); m = ob.modifiers.new("s", "SOLIDIFY"); m.thickness = .9 * S
    for i in range(n):
        t = (2 * i + 1) / (2 * n) * 2 * math.pi; ball(13.9 * math.cos(t), 21.6, 13.9 * math.sin(t), 1.1, 1.1, 1.1, "red" if i % 2 else "accent", 10)

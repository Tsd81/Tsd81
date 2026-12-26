"""Cars, the police car, the helicopter and a tree."""
from kit import *
import kit
from dirt import panel

def wheel(g, f, y, x, r, w):
    group(g); s = 1 if x > 0 else -1; c = (f, y, x)
    tyre(c, r, w, r * .68, "street", 28)
    lathe(c, [(r * .7, -w * .36), (r * .7, w * .36), (r * .6, w * .34), (r * .58, -w * .34)], "rims", 28)
    fx = x + s * w * .22
    cyl((f, y, fx - .8), (f, y, fx + .8), r * .16, "rims", sides=12)
    for k in range(5):
        t = k / 5 * 2 * math.pi
        for d in (-.13, .13): tube([(f + math.sin(t) * r * .1, y + math.cos(t) * r * .1, fx), (f + math.sin(t + d) * r * .62, y + math.cos(t + d) * r * .62, fx)], 1.7, "rims", sides=5)
    disc((f, y), r * .5, x + s * .5, .8)

def car(o):
    """Smooth body: cross sections along the length, then arches, glass, lamps."""
    L, W, H = o["len"], o["wide"], o["high"]; wb = o["base"]; r = o["wheel"]; fa, ra = wb / 2 + o.get("shift", 0), -wb / 2 + o.get("shift", 0)
    hood, belt = o["hood"], o["belt"]; roof = o["roof"]  # roof: list of (f, y, half width) front to back
    group("body"); h = W / 2
    # lower body as cross sections: x, y pairs from sill to the middle of the hood
    def section(f, top, pinch):
        k = h * pinch
        return [(f, 20, k * .90), (f, 30, k * .985), (f, 48, k), (f, top - 14, k * .985), (f, top - 5, k * .955), (f, top - .6, k * .86), (f, top + 1.4, k * .5), (f, top + 2.2, 0)]
    fr, bk = L / 2, -L / 2
    st = [(fr - 1, hood - 16, .74), (fr - 7, hood - 9, .87), (fr - 24, hood - 4, .955), (fr - 60, hood, 1), (o["cowl"], belt, 1), (0, belt + 1, 1), (o["deck"], belt + 2, 1), (bk + 34, o["trunk"], .985), (bk + 9, o["trunk"] - 2, .92), (bk + 1, o["trunk"] - 9, .82)]
    # wheel arch cut-outs come from a boolean with cylinders
    bm = bmesh.new(); rings = []
    path = spline([np.array(sum([list(q) for q in section(*s)], [])) for s in st], 5)
    def full(p):
        q = p.reshape(-1, 3); m = q[::-1][1:].copy(); m[:, 2] *= -1
        return np.vstack([q, m])
    for p in path: rings.append([bm.verts.new(v(q)) for q in full(p)])
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    body = _body = kit._obj(bm, "body", angle=40)
    for f in (fa, ra):
        for s in (-1, 1):
            cut = cyl((f, r + 1, s * (h - 26)), (f, r + 1, s * (h + 20)), r + 5.5, "body", sides=32); kit.pieces.pop(); cut.hide_render = True
            m = body.modifiers.new("cut", "BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"; m.solver = "EXACT"
            tube([(f + math.sin(t) * (r + 6), r + 1 + math.cos(t) * (r + 6), s * (h * .985)) for t in np.linspace(-1.75, 1.75, 9)], 1.6, "dark", 2, 6)
            cyl((f, r + 1, s * (h - 27)), (f, r + 1, s * (h - 25)), r + 5.4, "dark", sides=24)
    # glasshouse: glass body, roof skin and pillars
    g = [(o["cowl"] + 4, belt - 2, h * .80)] + roof + [(o["deck"] - 4, o["trunk"] + 1, h * .74)]
    top = [skin_row(p, h) for p in g]
    low = [(o["cowl"] + 4, belt - 3, h * .86)] + [(f, belt - 1, h * .925) for f, y, w in roof] + [(o["deck"] - 4, o["trunk"] - 2, h * .84)]
    for s in (-1, 1): panel(s, [low, [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + (1.2 if 0 < i < len(g) - 1 else 0), (a[2] + b[2]) / 2 + 1.6) for i, (a, b) in enumerate(zip(low, g))], g], "glass", .8, 5, 4)
    roofz = [[(f, y + (2.6 if 0 < i < len(g) - 1 else .6) * (1 - q * q), w * q) for i, (f, y, w) in enumerate(g)] for q in (-1, -.5, 0, .5, 1)]
    skin(roofz, .8, "glass", 5, 4)
    rr = roof
    skin([[(f, y + 2.6 * (1 - q * q) + .7, w * q * 1.012) for f, y, w in rr] for q in (-1, -.8, -.4, 0, .4, .8, 1)], 1.0, "body", 5, 3)
    for s in (-1, 1):
        for i, j in ((0, 1), (len(g) - 1, len(g) - 2)): tube([(low[i][0], low[i][1], low[i][2] * s), (g[j][0], g[j][1] + .4, g[j][2] * s)], [3.4, 2.2], "body", flat=.7)
        for f in o.get("pillars", (-6,)): 
            i = min(range(len(rr)), key=lambda q: abs(rr[q][0] - f)); tube([(f, belt - 1, h * .94 * s), (f - 2, rr[i][1], rr[i][2] * 1.0 * s)], [2.6, 2.2], "dark", flat=.5)
        # door lines, handles, mirrors, sill
        for f in o.get("doors", (o["cowl"] - 4, -6, o["deck"] + 6)): tube([(f + 2, 27, s * h * .992), (f, 48, s * h * 1.0), (f - 1, belt - 12, s * h * .988), (f - 2, belt - 4, s * h * .955)], .45, "dark", 4, 5)
        for f in (-1, o["deck"] + 13): tube([(f, belt - 15, s * h * .995), (f - 12, belt - 14.6, s * h * .995)], 1.1, "metal2", sides=8)
        ball(o["cowl"] - 14, belt + 5, s * (h + 7), 5, 5, 8, "body", 16); box(o["cowl"] - 18, belt + 5, s * (h + 7), .8, 7, 12, 0, "glass", .2)
        tube([(fa - r - 8, 21, s * h * .92), (ra + r + 8, 21, s * h * .92)], 2.4, "dark", sides=8)
        # lamps
        panel(s, [[(fr - 3.4, hood - 13.6, h * .46), (fr - 7.2, hood - 11, h * .74), (fr - 25, hood - 8.6, h * .965)], [(fr - .6, hood - 23, h * .46), (fr - 5, hood - 22, h * .78), (fr - 23, hood - 17.6, h * .985)]], "light", 3, 5, 3)
        panel(s, [[(bk + 1, o["trunk"] - 13, h * .34), (bk + 2.4, o["trunk"] - 11, h * .80), (bk + 18, o["trunk"] - 9.4, h * .985)], [(bk - .4, o["trunk"] - 24, h * .34), (bk + 1, o["trunk"] - 24, h * .82), (bk + 16, o["trunk"] - 21.4, h * .995)]], "tail", 3, 5, 3)
        cyl((bk + 6, 24, s * h * .55), (bk - 1, 24, s * h * .55), 3.4, "metal", sides=14)
    # grille, bumpers, plates
    skin([[(fr - 1.4, hood - 18, -h * .40), (fr + 1.0, hood - 17, 0), (fr - 1.4, hood - 18, h * .40)], [(fr - .6, hood - 33, -h * .40), (fr + 1.8, hood - 33, 0), (fr - .6, hood - 33, h * .40)]], 1.4, "dark", 5, 3)
    for k in range(4): tube([(fr + .2, hood - 20.6 - k * 3.4, -h * .38), (fr + 2.2, hood - 20.2 - k * 3.4, 0), (fr + .2, hood - 20.6 - k * 3.4, h * .38)], .6, "metal2", 4, 6)
    skin([[(fr - 8, 33, -h * .84), (fr + 1.6, 32, 0), (fr - 8, 33, h * .84)], [(fr - 9, 21, -h * .82), (fr - 1, 20, 0), (fr - 9, 21, h * .82)]], 2, "dark", 7, 3)
    skin([[(bk + 7, 36, -h * .82), (bk - 1, 36, 0), (bk + 7, 36, h * .82)], [(bk + 9, 21, -h * .80), (bk + 2, 21, 0), (bk + 9, 21, h * .80)]], 2, "dark", 7, 3)
    box(bk - .6, o["trunk"] - 20, 0, 1, 12, 42, 0, "metal2", .3)
    box(0, 22, 0, wb - 2 * r - 10, 8, W * .84, 0, "dark", 2)
    for f, g_ in ((fa, "front"), (ra, "rear")):
        for s in (-1, 1): wheel(g_ + ("R" if s > 0 else "L"), f, r, s * (h - 12), r, 21)
    if o.get("police"):
        group("body"); k = roof[len(roof) // 2]
        box(k[0] + 4, k[1] + 5, 0, 24, 2.4, 100, 0, "dark", .8)
        for s in (-1, 1): box(k[0] + 4, k[1] + 9.6, s * 29, 22, 8, 44, 0, "blue" if s > 0 else "red", 2.4, 3)
        box(k[0] + 4, k[1] + 9.4, 0, 22, 7, 13, 0, "metal", 2)
        tube([(fr + 1, 24, -26), (fr + 8, 30, -27), (fr + 8, 62, -27), (fr + 5, 68, -25), (fr + 5, 68, 25), (fr + 8, 62, 27), (fr + 8, 30, 27), (fr + 1, 24, 26)], 2.2, "dark", 5, 10)
        tube([(fr + 8.6, 48, -27), (fr + 8.6, 48, 27)], 1.8, "dark")
        for s in (-1, 1): panel(s, [[(o["cowl"] - 6, belt - 7, h * .985), (0, belt - 7, h * .99), (o["deck"] + 6, belt - 7, h * .985)], [(o["cowl"] - 4, 48, h * 1.008), (0, 48, h * 1.008), (o["deck"] + 4, 48, h * 1.008)], [(o["cowl"] - 2, 29, h * .995), (0, 29, h * .995), (o["deck"] + 2, 29, h * .995)]], "white", .6, 6, 4)

def skin_row(p, h): return p

SEDAN = dict(len=470, wide=184, high=146, base=280, wheel=33.5, hood=88, belt=96, cowl=78, deck=-112, trunk=104, roof=[(22, 141, 60), (-8, 146, 63), (-46, 145, 62), (-84, 134, 58)], pillars=(-10,), doors=(74, -10, -92))
SUV = dict(len=466, wide=192, high=172, base=276, wheel=37, hood=104, belt=112, cowl=92, deck=-196, trunk=114, roof=[(44, 163, 64), (4, 170, 68), (-70, 170, 68), (-160, 166, 66), (-196, 156, 62)], pillars=(4, -92), doors=(84, 2, -92))
HATCH = dict(len=406, wide=178, high=148, base=256, wheel=32, hood=90, belt=98, cowl=78, deck=-160, trunk=100, roof=[(26, 143, 60), (-8, 148, 63), (-70, 147, 62), (-130, 138, 58), (-158, 124, 56)], pillars=(-10, -100), doors=(74, -10, -96))

def heli(o):
    group("body")
    loft([(250, 120, 10, 10, 0, 2.2, 0), (232, 126, 44, 38, 0, 2.3, 0), (180, 142, 76, 66, 0, 2.5, 0), (90, 152, 84, 78, 0, 2.7, 0), (-10, 154, 80, 74, 0, 2.7, 0), (-80, 168, 48, 46, 0, 2.5, 0), (-150, 182, 22, 22, 0, 2.2, 0)], "body", 7, 36)
    loft([(253, 124, 9, 9, 0, 2.2, 0), (236, 136, 42, 34, 0, 2.3, 0), (186, 156, 74, 57, 0, 2.5, 0), (130, 172, 80, 60, 0, 2.7, 0), (108, 176, 78, 57, 0, 2.7, 0)], "glass", 7, 32)
    tube([(-130, 180, 0), (-300, 200, 0), (-470, 214, 0)], [23, 15, 10], "body", 6, 18)
    plate([(-440, 212), (-500, 300), (-530, 304), (-506, 212), (-524, 160), (-496, 160)], 0, 7, "body", 1.6)
    plate([(-400, 0 + 206), (-430, 206), (-430, 209), (-400, 209)], 0, 150, "body", 1)
    for s in (-1, 1): plate([(-385, 190), (-440, 190), (-446, 250), (-400, 250)], s * 75, 3, "accent2", 1)
    loft([(40, 236, 26, 14, 0, 3, 0), (-20, 240, 34, 22, 0, 3, 0), (-90, 224, 22, 16, 0, 3, 0)], "dark", 5, 24); cyl((0, 240, 0), (0, 292, 0), 6, "metal2")
    for s in (-1, 1):
        tube([(190, 30, s * 88), (170, 18, s * 92), (0, 16, s * 92), (-110, 16, s * 92)], 4.4, "dark", 5, 12)
        for f in (110, -50): tube([(f, 92, s * 58), (f, 56, s * 82), (f - 3, 18, s * 92)], 3.4, "dark", 5, 10)
        panel(s, [[(84, 192, 77), (30, 196, 78), (-30, 190, 74)], [(86, 156, 85), (30, 156, 85), (-32, 156, 81)]], "glass", 2, 5, 3)
        panel(s, [[(100, 146, 86.4), (20, 146, 85.4), (-60, 160, 63)], [(100, 124, 84), (20, 124, 83), (-60, 144, 62)]], "white", 1.4, 6, 3)
    ball(150, 74, 0, 16, 16, 16, "dark"); cyl((156, 70, 0), (170, 62, 0), 12, "light", sides=24, bevel=1)
    ball(-20, 262, 14, 6, 6, 6, "red", 12)
    group("rotor"); cyl((0, 288, 0), (0, 300, 0), 14, "metal2", bevel=2)
    for k in range(4):
        t = k / 4 * 2 * math.pi + .4; o_ = box(0, 298, 0, 480, 3, 24, 0, "dark", .8); o_.data.transform(Matrix.Translation((0, 2.52, 0))); o_.data.transform(Matrix.Rotation(t, 4, "Z"))
    group("tail"); 
    for k in range(3):
        t = k / 3 * 2 * math.pi; tube([(-500, 214, 12), (-500 + math.sin(t) * 52, 214 + math.cos(t) * 52, 12)], 4.6, "dark", flat=.2)
    cyl((-500, 214, 4), (-500, 214, 16), 6, "metal2", bevel=1)

def tree(o):
    """Trunk with branches and a crown of leaf clumps with a bumpy surface."""
    group("trunk"); rng = np.random.default_rng(o["seed"]); H = o["high"]
    tube([(0, 0, 0), (2, H * .2, 1), (-3, H * .42, -2), (0, H * .62, 0)], [H * .036, H * .026, H * .022, H * .014], "wood", 5, 9)
    ends = []
    for k in range(6):
        t = k / 6 * 2 * math.pi + rng.uniform(-.3, .3); y = H * rng.uniform(.36, .5); q = H * rng.uniform(.16, .24)
        e = (math.sin(t) * q, y + H * rng.uniform(.14, .26), math.cos(t) * q); ends.append(e)
        tube([(0, y, 0), (e[0] * .5, y + (e[1] - y) * .35, e[2] * .5), e], [H * .014, H * .01, H * .005], "wood", 4, 6)
    group("leaves")
    for (f, y, x), r in [(e, H * rng.uniform(.13, .17)) for e in ends] + [((rng.uniform(-1, 1) * H * .08, H * .78, rng.uniform(-1, 1) * H * .08), H * .2), ((0, H * .62, 0), H * .2)]:
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1); c = v((f, y, x)); ph = rng.uniform(0, 9, 3)
        for q in bm.verts:
            p = q.co.copy(); n = math.sin(p.x * 7 + ph[0]) * math.sin(p.y * 7 + ph[1]) * math.sin(p.z * 7 + ph[2]) * .16 + rng.uniform(-.09, .09)
            q.co = c + Vector((p.x, p.y, p.z * .84)) * r * (1 + n) * S
        kit._obj(bm, "leaf", smooth=False)

def palm(o):
    group("trunk"); rng = np.random.default_rng(3)
    P = [(0, 0, 0), (6, 160, 2), (22, 380, 4), (52, 600, 6), (70, 700, 6)]
    tube(P, [22, 16, 14, 12, 11], "wood", 5, 9)
    group("leaves"); T = P[-1]
    for k in range(11):
        a = k / 11 * 2 * math.pi + rng.uniform(-.15, .15); L = rng.uniform(260, 320); up = rng.uniform(50, 95); w = 34
        at = lambda d, y, q: (T[0] + math.cos(a) * d - math.sin(a) * q, T[1] + y, T[2] + math.sin(a) * d + math.cos(a) * q)
        line = [(8, 4, 5), (L * .3, up, w), (L * .65, up * .8, w), (L * .9, -up * .3, w * .6), (L, -up * 1.2, 4)]
        skin([[at(d, y - 16 * (q / w if w else 0), q) for d, y, q in line], [at(d, y + 6, 0) for d, y, q in line], [at(d, y - 16 * (q / w), -q) for d, y, q in line]], 2, "leaf", 3, 2)
    for k in range(5):
        a = k / 5 * 6.28; ball(T[0] + math.cos(a) * 16, T[1] - 8, T[2] + math.sin(a) * 16, 11, 12, 11, "wood", 10)

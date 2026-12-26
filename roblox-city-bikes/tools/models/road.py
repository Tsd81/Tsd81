"""Street bikes: the small naked, the big naked, the superbike."""
from kit import *
import kit
from dirt import front_end, rear_arm, shock, peg, engine, panel, seat_long, fork_line

def base(o):
    R, F, P = o["R"], o["F"], o["pivot"]
    group("front"); tyre(F, o["fr"], o["fw"], o["frim"], "street"); cast(F, o["frim"], o["fw"] * .74, o.get("arms", 5), 4, 10, o.get("y", True), o.get("armt", 2.2))
    group("rear"); tyre(R, o["rr"], o["rw"], o["rrim"], "street"); cast(R, o["rrim"], o["rw"] * .8, o.get("arms", 5), 4.6, 12, o.get("y", True), o.get("armt", 2.3))
    front_end(o); rear_arm(o); group("front")
    if o.get("twin"): disc(F, o["fdisc"], 6.6); group("fork"); box(F[0] - 7.6, F[1] + 9, 7.4, 6, 11, 5, 24, "dark", 1.2); box(F[0] - 7.6, F[1] + 9, -7.4, 6, 11, 5, 24, "dark", 1.2)
    # close front mudguard on the slider
    group("fork"); r = o["fr"] + 2; w = o["fw"] / 2 + 1.2
    skin([[(F[0] + r * math.sin(a), F[1] + r * math.cos(a) + dy, x * w) for a in (.62, .2, -.3, -.8, -1.3)] for x, dy in ((-1, -4.5), (-.8, -1.2), (0, .4), (.8, -1.2), (1, -4.5))], .45, "body", 6, 3)
    for s in (-1, 1): plate([(F[0] - 4, F[1] + 11), (F[0] - 1, F[1] + 11), (F[0] + 3, F[1] + r - 5), (F[0] - 12, F[1] + r - 7)], s * (w + .6), .8, "dark", .3)
    group("body")

def mirrors(o, top, hx, fairing=False):
    group("body" if fairing else "fork")
    for s in (-1, 1):
        a = (hx - 2, top + 13, s * 21) if not fairing else (hx + 15, top + 3, s * 13)
        b = (hx + 3, top + 27, s * 29) if not fairing else (hx + 14, top + 11, s * 29)
        tube([a, ((a[0] + b[0]) / 2 + 2, (a[1] + b[1]) / 2 + 2, s * (abs(a[2]) + 4)), b], .7, "dark", 5, 8)
        loft([(b[0] + 3, b[1] + 1, 3, 1.6, 0, 3, 0), (b[0] + 1.4, b[1] + 1, 7, 3.8, 0, 3.4, 0), (b[0] - .8, b[1] + 1, 7.4, 4.0, 0, 3.4, 0)], "dark", 3, 20)
        kit.pieces[-1][0].location.x = s * abs(b[2]) * S

def tail_bits(f, y, w=8):
    box(f, y, 0, 3, 3, w, 10, "tail", .9)
    plate([(f + 4, y - 1), (f - 16, y - 13), (f - 28, y - 25), (f - 26, y - 26), (f - 12, y - 15), (f + 9, y - 3)], 0, 5, "dark", .6)
    box(f - 27, y - 25, 0, 1, 11, 17, 34, "metal2", .4)
    for s in (-1, 1): tube([(f - 7, y - 10, s * 2), (f - 10, y - 10, s * 12)], .7, "dark"); ball(f - 10, y - 10, s * 13, 1.8, 1.7, 2.6, "accent", 12)

def grom(o):
    base(o); R, F, P = o["R"], o["F"], o["pivot"]; top = o["clamp"]; hx = fork_line(F, o["rake"], top) - 3
    cyl((hx + 5, top - 13, 0), (hx, top - 1, 0), 3, "frame", bevel=.3)
    tube([(hx + 1, top - 6, 0), (hx - 12, top - 14, 0), (P[0] + 6, 52, 0), (P[0] - 3, P[1] + 4, 0)], 3.0, "frame", 6, 14)
    for s in (-1, 1): tube([(P[0] + 6, 52, s * 4), (P[0] - 16, 62, s * 6), (P[0] - 46, 70, s * 5)], 1.5, "frame", 5, 10); tube([(P[0], P[1] + 4, s * 6), (P[0] - 10, 52, s * 6), (P[0] - 30, 65, s * 5)], 1.2, "frame", 5, 10)
    e = dict(o, fins=True, exhaust="metal2", exhaust_path=[(P[0] + 33, 41, 2), (P[0] + 36, 36, 5), (P[0] + 28, 24, 9), (P[0] + 12, 19, 11), (P[0] - 4, 23, 13)], canend=(P[0] - 30, 38, 14.5))
    # lying single
    c = (P[0] + 12, P[1] + 1)
    plate([(P[0] - 1, P[1] + 7), (P[0] - 1, P[1] - 7), (c[0] + 4, c[1] - 10), (c[0] + 12, c[1] - 5), (c[0] + 12, c[1] + 8), (c[0] + 2, c[1] + 11)], 0, 20, "metal2", 1.8, 3, seg=3)
    for s in (-1, 1): cyl((c[0] + 2, c[1], s * 9), (c[0] + 2, c[1], s * 12.6), 8, "dark", sides=28, bevel=1); cyl((c[0] + 2, c[1], s * 12), (c[0] + 2, c[1], s * 13), 3, "accent", sides=18, bevel=.2)
    for k in range(6): box(c[0] + 15 + k * 2, c[1] + 3 + k * .25, 0, .9, 15, 15, 7, "metal2", .2)
    box(c[0] + 21, c[1] + 4, 0, 13, 11, 11, 7, "metal2", 1); box(c[0] + 30, c[1] + 5, 0, 8, 14, 14, 7, "dark", 1.5)
    p = e["exhaust_path"]; tube(p, 1.8, "metal2", 6, 12); a, b = np.array(p[-1], float), np.array(e["canend"], float)
    tube([a, a + (b - a) * .2, a + (b - a) * .9, b], [2.2, 4.8, 5.2, 4], "dark", 4, 18); cyl(b - (b - a) * .02, b + (b - a) * .05, 2, "metal", bevel=.2)
    # tank, shrouds, seat, tail
    loft([(hx - 3, top - 4, 5, 4, -10, 3, 0), (hx - 9, top - 4, 9.4, 7.6, -10, 3, 0), (hx - 22, top - 8, 10.8, 9.0, -14, 3.2, 0), (hx - 34, top - 15, 7.6, 7.4, -18, 3, 0), (hx - 40, top - 18, 5, 5, -16, 3, 0)], "body", 6, 28)
    for s in (-1, 1): panel(s, [[(hx - 26, top - 5, 10.5), (hx - 10, top - 3, 11.4), (hx + 3, top - 6, 13)], [(hx - 27, top - 13, 11.2), (hx - 11, top - 14, 13.2), (hx + 7, top - 16, 15)], [(hx - 20, top - 21, 10.6), (hx - 9, top - 25, 12.4), (hx + 2, top - 29, 13)]], nu=6, nv=5); panel(s, [[(hx - 22, top - 11, 12.2), (hx - 9, top - 11.6, 14), (hx + 3, top - 13, 15.4)], [(hx - 18, top - 17, 11.8), (hx - 9, top - 19, 13.6), (hx, top - 22, 14.6)]], "side", .5, 6, 3)
    b = hx - 32
    seat_long([(b + 2, 63.5, 5, 2.6, -14, 3, .2), (b - 6, 62.6, 8.2, 4, -4, 3.4, .2), (b - 22, 63.6, 11, 4.2, 4, 3.8, .2), (b - 34, 67.6, 10, 4.0, 2, 3.8, .2), (b - 50, 69.6, 8.6, 3.4, -4, 3.6, .2), (b - 58, 70.4, 6, 2, -8, 3, .2)])
    for s in (-1, 1): panel(s, [[(b - 4, 59, 8.4), (b - 26, 61.6, 10.6), (b - 60, 70.4, 6)], [(b - 6, 54, 9), (b - 28, 57.6, 10.6), (b - 62, 67.6, 5.6)]], "side", nu=6, nv=3)
    tail_bits(b - 61, 67, 9); shock((P[0] - 4, 58, 0), (P[0] - 14, P[1] + 5, 0), 3.2, False); peg((P[0] - 2, P[1] - 8), 10)
    lamp(F, o, top); mirrors(o, top, hx)

def lamp(F, o, top, big=False):
    group("fork"); rake = o["rake"]; f = fork_line(F, rake, top - 6)
    k = 1.25 if big else 1
    loft([(f + 3, top - 5, 6 * k, 6 * k, 0, 2.6, 0), (f + 9, top - 6, 9 * k, 8.4 * k, 8, 2.8, 0), (f + 14, top - 7.4, 7.8 * k, 7 * k, 14, 2.8, 0)], "body", 4, 26)
    for s in (-1, 1): loft([(f + 13.4, top - 6.6, 5.6 * k, 2.1 * k, 14, 3, 0), (f + 14.9, top - 7.0, 5.2 * k, 1.7 * k, 14, 3, 0)], "light", 2, 18); break
    loft([(f + 13.2, top - 11.2, 3.0, 2.4, 14, 2.4, 0), (f + 14.6, top - 11.6, 2.7, 2.1, 14, 2.4, 0)], "light", 2, 18)
    box(f - 1, top + 5, 0, 3, 8, 13, 28, "dark", .8); box(f - 2.8, top + 5.4, 0, .4, 6.4, 11, 28, "screen", .1)
    group("body")

def big_engine(o, four=False):
    """Two or four cylinders leaning forward, side covers, header pipes."""
    P, F = o["pivot"], o["F"]; c = (P[0] + 24, P[1] - 1); n = 4 if four else 2; W = 34 if four else 30
    plate([(P[0] + 3, P[1] + 9), (P[0] + 2, P[1] - 6), (P[0] + 10, P[1] - 14), (c[0] + 7, c[1] - 14), (c[0] + 15, c[1] - 7), (c[0] + 16, c[1] + 4), (c[0] + 9, c[1] + 12), (P[0] + 14, P[1] + 15)], 0, W - 8, "metal2", 2, 3, seg=3)
    for s, r in ((1, 10.5), (-1, 9)):
        cyl((c[0] - 1, c[1], s * (W / 2 - 5)), (c[0] - 1, c[1], s * (W / 2)), r, "dark", r2=r - 1.2, sides=32, bevel=1)
        cyl((P[0] + 11, P[1] + 2, s * (W / 2 - 6)), (P[0] + 11, P[1] + 2, s * (W / 2 - 1.6)), 6.4, "dark", sides=28, bevel=.8)
        for k in range(8):
            t = k / 8 * 2 * math.pi; cyl((c[0] - 1 + math.sin(t) * (r - 1.8), c[1] + math.cos(t) * (r - 1.8), s * W / 2), (c[0] - 1 + math.sin(t) * (r - 1.8), c[1] + math.cos(t) * (r - 1.8), s * (W / 2 + .8)), .7, "metal", sides=6)
    a = np.array((c[0] + 6, c[1] + 9)); t = math.radians(38 if four else 30); u = np.array((math.sin(t), math.cos(t))); w = np.array((u[1], -u[0]))
    q = lambda f, y: tuple(a + u * y + w * f)
    plate([q(-8, 0), q(8, 0), q(7.6, 14), q(-7.6, 14)], 0, W - 8, "metal2", 1)
    for k in range(5): plate([q(-8.8, 1.5 + k * 2.4), q(8.8, 1.5 + k * 2.4), q(8.8, 2.4 + k * 2.4), q(-8.8, 2.4 + k * 2.4)], 0, W - 7, "metal2", .2)
    plate([q(-8.4, 14), q(8.4, 14), q(8, 23), q(4, 27), q(-5, 27), q(-8.4, 22)], 0, W - 6, "dark", 1.6, seg=3)
    # headers
    for i in range(n):
        x = (i - (n - 1) / 2) * (5.6 if four else 9)
        h = q(9, 19)
        tube([(h[0] - 1, h[1], x), (h[0] + 5, h[1] - 3, x), (h[0] + 6, h[1] - 14, x * .95), (c[0] + 17, c[1] - 9, x * .8), (c[0] + 4, c[1] - 17.5, x * .5), (P[0] + 6, P[1] - 17, 3 + x * .25)], 1.9, o.get("exhaust", "chrome"), 6, 12)
    return c, q

def naked(o):
    base(o); R, F, P = o["R"], o["F"], o["pivot"]; top = o["clamp"]; hx = fork_line(F, o["rake"], top) - 3
    cyl((hx + 7, top - 17, 0), (hx, top - 1, 0), 3.6, "frame", bevel=.4)
    c, q = big_engine(o)
    for s in (-1, 1):
        tube([(hx + 2, top - 6, s * 4), (hx - 10, top - 15, s * 13), (P[0] + 18, 64, s * 15), (P[0] + 2, 54, s * 14), (P[0], P[1] - 5, s * 12)], [2.8, 2.8, 2.6, 2.6, 2.6], "frame", 6, 12)
        tube([(hx + 5, top - 14, s * 4), (hx - 4, 62, s * 14), (P[0] + 18, 63, s * 15)], 2.0, "frame", 6, 12)
        tube([(P[0] + 8, 62, s * 11), (P[0] - 18, 72, s * 8), (P[0] - 50, 82, s * 6)], 1.7, "frame", 5, 10); tube([(P[0] + 1, 54, s * 11), (P[0] - 14, 64, s * 8), (P[0] - 34, 77, s * 6)], 1.4, "frame", 5, 10)
        box(hx + 3.5, 52, s * 7, 3.4, 26, 14, 14, "metal2", .6)
    for k in range(12): box(hx + 5.6 + (k - 6) * -.5, 41 + k * 2, 0, .6, .5, 27, 14, "dark", 0)
    tube([(P[0] + 6, P[1] - 17, 3), (P[0] - 8, P[1] - 15, 9), (P[0] - 14, P[1] - 8, 13)], 2.6, "metal2", 5, 14)
    tube([(P[0] - 13, P[1] - 9, 12.6), (P[0] - 16, P[1] - 6, 13.4), (P[0] - 38, P[1] + 7, 16), (P[0] - 42, P[1] + 9.4, 16.4)], [3, 6.2, 6.6, 4.6], "dark", 5, 20, flat=.8); cyl((P[0] - 41, P[1] + 9, 16.3), (P[0] - 44, P[1] + 10.6, 16.6), 2.6, "metal", bevel=.2)
    loft([(hx - 1, top - 1, 6, 4, -8, 2.8, 0), (hx - 8, top - 1, 12, 9, -8, 2.8, 0), (hx - 22, top - 3, 15, 12, -12, 2.8, 0), (hx - 38, top - 11, 11, 10.4, -18, 2.8, 0), (hx - 48, top - 17, 7, 6.6, -18, 2.8, 0)], "body", 7, 32)
    cyl((hx - 16, top + 8, 0), (hx - 15.6, top + 10, 0), 3.6, "metal2", sides=24, bevel=.4)
    for s in (-1, 1):
        panel(s, [[(hx - 32, top - 6, 12), (hx - 14, top - 2, 15.4), (hx + 4, top - 6, 16)], [(hx - 30, top - 13, 13), (hx - 13, top - 13, 17.4), (hx + 10, top - 15, 19)], [(hx - 20, top - 22, 14), (hx - 9, top - 25, 16.6), (hx + 6, top - 28, 17)]], nu=7, nv=5)
        k = surface([[(hx - 32, top - 6, 12), (hx - 14, top - 2, 15.4), (hx + 4, top - 6, 16)], [(hx - 30, top - 13, 13), (hx - 13, top - 13, 17.4), (hx + 10, top - 15, 19)], [(hx - 20, top - 22, 14), (hx - 9, top - 25, 16.6), (hx + 6, top - 28, 17)]], s, .7)
        strip(k, [(.03, .35, .37), (.4, .3, .46), (.95, .22, .56)]); strip(k, [(.1, .61, .62), (.5, .66, .74), (.95, .7, .84)], "side"); screws(k, [(.1, .15), (.3, .92)])
        panel(s, [[(hx - 6, top - 9, 18.6), (hx + 6, top - 12, 19.4)], [(hx - 7, top - 18, 17.8), (hx + 4, top - 23, 18.4)]], "dark", .5, 4, 3)
    b = hx - 42
    seat_long([(b + 1, 76, 6, 3, -16, 3, .2), (b - 7, 74.4, 9.6, 4.4, -6, 3.4, .2), (b - 24, 74.6, 13, 4.6, 3, 3.8, .2), (b - 36, 80, 11, 4.4, 4, 3.8, .2), (b - 50, 83.6, 9.4, 3.8, -4, 3.6, .2), (b - 60, 85.4, 6, 2.2, -8, 3, .2)])
    for s in (-1, 1): panel(s, [[(b - 2, 70, 10), (b - 28, 73, 12), (b - 48, 81, 9.4), (b - 68, 88, 4)], [(b - 4, 64, 10.6), (b - 26, 67, 12), (b - 46, 76.6, 9), (b - 68, 85.4, 4)]], "side", nu=6, nv=3)
    tail_bits(b - 66, 83, 8); shock((P[0] - 2, 62, 0), (P[0] - 14, P[1] + 4, 0), 3.8, False); peg((P[0] - 4, P[1] - 5), 13)
    lamp(F, o, top, True); mirrors(o, top, hx)

def sport(o):
    base(o); R, F, P = o["R"], o["F"], o["pivot"]; top = o["clamp"]; hx = fork_line(F, o["rake"], top) - 3
    cyl((hx + 7, top - 17, 0), (hx, top - 1, 0), 3.8, "frame", bevel=.4)
    big_engine(o, True)
    for s in (-1, 1):
        tube([(hx + 2, top - 8, s * 5), (hx - 12, top - 15, s * 14), (P[0] + 18, 62, s * 17), (P[0] + 2, 53, s * 15), (P[0], P[1] - 4, s * 13)], [4.6, 5, 5, 4.6, 4], "frame", 6, 14, flat=.5)
    # tank
    loft([(hx - 4, top + 1, 7, 3.6, -4, 2.8, 0), (hx - 10, top + 1.4, 13, 8, -4, 2.8, 0), (hx - 24, top + .6, 16, 11.6, -8, 2.8, 0), (hx - 40, top - 8, 12, 11, -22, 2.8, 0), (hx - 49, top - 15, 7.6, 6, -24, 2.8, 0)], "body", 7, 32)
    cyl((hx - 17, top + 11.4, 0), (hx - 16.8, top + 12.8, 0), 3.4, "metal2", sides=24, bevel=.3)
    n = hx + 40  # tip of the nose
    for s in (-1, 1):
        # upper cowl
        cowl = [[(n - 1, top - 12, 1.2), (n - 8, top - 2.4, 6.6), (n - 20, top + 6, 10.4), (n - 32, top + 6, 13)],
                  [(n - .4, top - 14.6, 2.0), (n - 9, top - 9, 12.6), (n - 24, top - 4, 19), (n - 40, top - 4, 21)],
                  [(n - 3, top - 18.6, 2.2), (n - 12, top - 19, 12.4), (n - 27, top - 18, 19.6), (n - 46, top - 17, 21.5)],
                  [(n - 9, top - 23.6, 2.0), (n - 17, top - 27, 9.8), (n - 30, top - 30, 17.4), (n - 48, top - 31, 20.5)]]
        panel(s, cowl, nu=7, nv=6); k = surface(cowl, s, .95)
        strip(k, [(.3, .55, .56), (.7, .5, .6), (.99, .44, .66)]); strip(k, [(.35, .73, .74), (.75, .74, .8), (.99, .74, .86)], "side")
        # side and belly fairing
        belly = [[(hx - 6, top - 19, 21.4), (hx + 6, top - 19.6, 20.4), (hx + 15, top - 25, 16)],
                  [(hx - 14, 58, 21.4), (hx + 1, 56, 21), (hx + 14, 55, 16.4)],
                  [(hx - 28, 43, 20.4), (hx - 8, 40, 20.4), (hx + 7, 40, 15.4)],
                  [(hx - 44, 27, 16.6), (hx - 22, 24.6, 17), (hx - 3, 27, 12)],
                  [(hx - 50, 19, 7), (hx - 26, 16.6, 8), (hx - 10, 19, 5)]]
        panel(s, belly[:4], nu=7, nv=6); panel(s, belly[3:], "side", nu=7, nv=4); k = surface(belly, s, 1.0)
        strip(k, [(.04, .2, .21), (.5, .16, .28), (.98, .08, .36)]); strip(k, [(.02, .62, .63), (.5, .6, .7), (.98, .56, .75)], "side"); screws(k, [(.06, .35), (.92, .5), (.1, .7), (.5, .04)])
        for k in range(1, 3): panel(s, [[(hx - 11 - k * 5, 55 - k * 6, 21.9), (hx + 3 - k * 5, 52 - k * 6, 21.6)], [(hx - 12 - k * 5, 52.4 - k * 6, 21.8), (hx + 2 - k * 5, 49.4 - k * 6, 21.4)]], "dark", .5, 3, 2)
        # eyes
        panel(s, [[(n - 2.6, top - 12.0, 4.6), (n - 8.4, top - 8.0, 12.8), (n - 17, top - 5.6, 18.2)], [(n - 1.8, top - 14.2, 5.0), (n - 8.2, top - 11.2, 14.0), (n - 17, top - 7.6, 19.0)]], "light", 1.6, 5, 2)
        panel(s, [[(n - 5, top - 20, 1.6), (n - 9, top - 20, 7)], [(n - 7, top - 22.6, 1.6), (n - 11, top - 23.6, 6.4)]], "dark", .8, 3, 2)
    # screen
    skin([[(n - 22, top + 4.6, -10), (n - 31, top + 13, -9.5), (n - 38, top + 17, -8)], [(n - 12, top + 1.6, 0), (n - 25, top + 14.6, 0), (n - 36, top + 21, 0)], [(n - 22, top + 4.6, 10), (n - 31, top + 13, 9.5), (n - 38, top + 17, 8)]], .35, "screen", 6, 6)
    skin([[(n - 9, top - 3.5, -5.4), (n - 21, top + 5.4, -10)], [(n - 4, top - 6.4, 0), (n - 12, top + 2, 0)], [(n - 9, top - 3.5, 5.4), (n - 21, top + 5.4, 10)]], .5, "body", 5, 6)
    box(n - 33, top + 7, 0, 3, 8, 14, 35, "dark", .6); box(n - 34.6, top + 7.6, 0, .4, 6.6, 12, 35, "screen", .1)
    b = hx - 46
    seat_long([(b + 1, 77, 6, 2.6, -18, 3, .2), (b - 7, 75, 10.4, 3.8, -6, 3.6, .2), (b - 22, 75.4, 13, 3.8, 3, 3.8, .2), (b - 31, 78.4, 11, 3.0, 8, 3.6, .2)])
    loft([(b - 27, 83, 9, 3.6, 4, 3.2, .3), (b - 36, 87.6, 9.6, 5.6, 6, 3.2, .3), (b - 50, 91.6, 8, 5.0, 0, 3.2, .3), (b - 64, 94.6, 4.6, 2.8, -8, 3, .3), (b - 70, 95.4, 2.6, 1.4, -8, 3, .3)], "body", 6, 26)
    for s in (-1, 1): panel(s, [[(b - 4, 71, 11), (b - 24, 76, 12.4), (b - 44, 87, 9.6), (b - 66, 94, 4.6)], [(b - 6, 65, 11.4), (b - 22, 69, 12), (b - 42, 81.6, 8.4), (b - 63, 91.4, 3.6)]], "side", nu=6, nv=3)
    tail_bits(b - 64, 91, 7); peg((P[0] - 8, P[1] + 2), 13); shock((P[0] - 2, 60, 0), (P[0] - 14, P[1] + 4, 0), 3.6, False)
    tube([(P[0] + 6, P[1] - 17, 3), (P[0] - 6, P[1] - 15, 9), (P[0] - 13, P[1] - 6, 14)], 2.8, "metal2", 5, 14)
    tube([(P[0] - 12, P[1] - 8, 13.4), (P[0] - 15, P[1] - 4, 14.4), (P[0] - 30, P[1] + 14, 18), (P[0] - 33, P[1] + 17.6, 18.6)], [3, 6, 6.4, 4.4], "metal2", 5, 20, flat=.8); cyl((P[0] - 32, P[1] + 16.6, 18.5), (P[0] - 35, P[1] + 20, 19), 2.6, "dark", bevel=.2)
    mirrors(o, top, hx, True)

def police(o):
    """The naked bike with a screen, boxes and lights."""
    naked(o); F, top = o["F"], o["clamp"]; f = fork_line(F, o["rake"], top)
    group("fork")
    skin([[(f + 14, top + 2, -13), (f + 6, top + 18, -13), (f - 2, top + 34, -11)], [(f + 21, top + 2, 0), (f + 13, top + 20, 0), (f + 4, top + 39, 0)], [(f + 14, top + 2, 13), (f + 6, top + 18, 13), (f - 2, top + 34, 11)]], .5, "screen", 5, 5)
    for s in (-1, 1): box(f + 14, top - 3, s * 12, 5, 6, 7, 10, "blue" if s > 0 else "red", 1.6)
    group("body")
    for s in (-1, 1):
        loft([(16, 62, 5, 9, 0, 5, 0), (10, 62, 7.4, 12.6, 0, 5, 0), (-26, 62, 7.4, 12.6, 0, 5, 0), (-31, 62, 5, 9, 0, 5, 0)], "body", 3, 20); kit.pieces[-1][0].location.x = s * 25 * S
        box(-8, 63, s * 33, 26, 7, .8, 0, "white", .2)
    box(-22, 92, 0, 26, 14, 30, 0, "body", 2.4); tube([(-30, 98, 0), (-30, 118, 0)], 1, "metal2"); box(-30, 121, 4, 5, 6, 8, 0, "blue", 1.6); box(-30, 121, -4, 5, 6, 8, 0, "red", 1.6)

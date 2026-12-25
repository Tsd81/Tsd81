"""ATVs."""
from kit import *
import kit
from dirt import panel, seat_long, engine, shock, peg

def quad(o):
    R, F = o["R"], o["F"]; tr, tf = o.get("track", 47), o.get("trackf", 50); P = (44, 34); up = o.get("up", 0)
    for g, c, r, w, rim, x in (("front", F, F[1], 18, 12.8, tf), ("rear", R, R[1], 25, 11.6, tr)):
        for s in (-1, 1):
            group(g + ("R" if s > 0 else "L")); p = (c[0], c[1], s * x)
            tyre(p, r, w, rim, "atv", 36)
            hw = w * .38
            lathe(p, [(rim + .9, -hw), (rim + .9, -hw + .8), (rim - 1.4, -hw + 1.6), (rim - 1.6, hw * .2), (rim - 1.4, hw - 1), (rim + .9, hw - .4), (rim + .9, hw), (rim - 2.6, hw * .9), (rim - 2.8, -hw * .9)], "rims", 40)
            fx = s * hw * .35
            lathe((c[0], c[1], s * x + fx), [(2, -.8), (rim * .55, -.9), (rim - 1.6, -.3), (rim - 1.6, .5), (rim * .55, 0), (2, .4)], "rims", 40)
            for k in range(8):
                t = k / 8 * 2 * math.pi; cyl((c[0] + math.sin(t) * rim * .72, c[1] + math.cos(t) * rim * .72, s * (x + hw * .35 - .4)), (c[0] + math.sin(t) * rim * .72, c[1] + math.cos(t) * rim * .72, s * (x + hw * .35 + .9)), 1.5, "dark", sides=12)
            cyl((c[0], c[1], s * (x + 1)), (c[0], c[1], s * (x + hw * .5 + 2)), 2.6, "metal", sides=16, bevel=.4)
    group("body")
    # axles and arms
    cyl((R[0], R[1], -tr), (R[0], R[1], tr), 2.0, "metal2"); cyl((R[0], R[1], -8), (R[0], R[1], 8), 6, "dark", bevel=1.2); disc(R, 9, 13); sprocket(R, 9, -11, "accent2"); chain(R, 8.8, (P[0] + 6, P[1] + 1), 3.8, -11)
    for s in (-1, 1): plate([(P[0], P[1] + 4), (R[0] + 8, R[1] + 5), (R[0] - 5, R[1] + 4), (R[0] - 5, R[1] - 4), (R[0] + 8, R[1] - 4), (P[0], P[1] - 4)], s * 7, 3, "metal2", .8)
    for s in (-1, 1):
        for y0, y1, w in ((30, F[1] - 4, 12), (42 + up * .5, F[1] + 6, 9)):
            for d in (-1, 1): tube([(F[0] - 6 + d * w, y0, s * 11), (F[0] - 1, y1, s * (tf - 11))], 1.4, "frame", 3, 10)
        plate([(F[0] - 4, F[1] - 7), (F[0] + 3, F[1] - 7), (F[0] + 2, F[1] + 9), (F[0] - 3, F[1] + 9)], s * (tf - 9), 3.6, "metal2", .8)
        disc((F[0], F[1]), 8.6, s * (tf - 6))
        a, b = np.array((F[0] - 10, 66 + up, s * 13.)), np.array((F[0] - 3, F[1] + 1, s * (tf - 17.)))
        cyl(a, a + (b - a) * .4, 2.2, "metal2", bevel=.3); cyl(a, b, .9, "metal"); spring(a + (b - a) * .1, a + (b - a) * .85, 3.4, 8, .6)
        tube([(F[0] - 10, 40, s * 4), (F[0] - 7, F[1] + 1, s * (tf - 10))], .9, "metal", 3, 8)
    # frame
    for s in (-1, 1):
        tube([(F[0] - 4, 44, s * 9), (F[0] - 4, 62 + up, s * 9), (F[0] - 26, 70 + up, s * 9), (P[0], 60 + up, s * 10), (P[0] - 34, 62 + up, s * 10)], 1.8, "frame", 6, 12)
        tube([(F[0] - 2, 50, s * 9), (F[0] - 4, 28, s * 10), (P[0] + 12, 25, s * 11), (P[0], 30, s * 10), (P[0] - 2, 58 + up, s * 10)], 1.8, "frame", 6, 12)
    # bumper
    tube([(F[0] + 4, 30, -10), (F[0] + 22, 40, -12), (F[0] + 25, 54, -9), (F[0] + 25, 54, 9), (F[0] + 22, 40, 12), (F[0] + 4, 30, 10)], 1.6, o.get("bumper", "metal2"), 6, 12)
    tube([(F[0] + 22, 42, -12), (F[0] + 22, 42, 12)], 1.3, o.get("bumper", "metal2"))
    skin([[(F[0] - 6, 28, -11), (P[0] + 10, 22.4, -12), (P[0] - 6, 27, -11)], [(F[0] - 6, 27, 0), (P[0] + 10, 21, 0), (P[0] - 6, 26, 0)], [(F[0] - 6, 28, 11), (P[0] + 10, 22.4, 12), (P[0] - 6, 27, 11)]], .7, "dark", 6, 4)
    engine(dict(R=R, F=(F[0] + 40, 40), pivot=(P[0], P[1] + 1), fins=o.get("fins", False), exhaust=o.get("exhaust", "metal2"), canend=(R[0] - 14, 64 + up, 14)))
    shock((P[0] - 6, 60 + up, 0), (R[0] + 24, R[1] + 4, 0), 4)
    peg((P[0] + 6, P[1] - 6), 13)
    for s in (-1, 1): plate([(P[0] + 20, 27), (R[0] + 32, 27), (R[0] + 34, 30), (P[0] + 18, 30)], s * 30, 16, "dark", 1.0); tube([(P[0] + 20, 28, s * 13), (P[0] + 18, 28.5, s * 40), (R[0] + 36, 28.5, s * 40), (R[0] + 34, 28, s * 12)], 1.2, "metal2", 4, 10)
    # steering
    group("fork"); a, b = np.array((F[0] - 14, 60 + up, 0.)), np.array((F[0] - 34, 92 + up, 0.))
    cyl(a, b, 1.8, "metal2"); h = (b[0], b[1] + 3)
    tube([(h[0] - 9, h[1] + 7.4, -40), (h[0] - 5, h[1] + 7.6, -22), (h[0], h[1] + .6, -9), (h[0], h[1], 0), (h[0], h[1] + .6, 9), (h[0] - 5, h[1] + 7.6, 22), (h[0] - 9, h[1] + 7.4, 40)], 1.35, "fork", 6, 12)
    tube([(h[0], h[1] + 2.6, -8), (h[0], h[1] + 3, 0), (h[0], h[1] + 2.6, 8)], [2.6, 3.2, 2.6], "body", 4, 14)
    for s in (-1, 1):
        g0, g1 = np.array((h[0] - 6, h[1] + 7.6, s * 27.)), np.array((h[0] - 9.2, h[1] + 7.4, s * 41.))
        cyl(g0, g1, 1.8, "rubber", sides=14, bevel=.3)
        for k in range(8): cyl(g0 + (g1 - g0) * (k + .5) / 8, g0 + (g1 - g0) * (k + .72) / 8, 2.0, "rubber", sides=14)
        box(h[0] - 4, h[1] + 7.6, s * 23, 5, 4, 4.4, 0, "dark", 1); tube([(h[0] - 2, h[1] + 7, s * 23), (h[0] - 1, h[1] + 6.6, s * 29), (h[0] - 4, h[1] + 6.4, s * 38)], .7, "metal", 4, 8, flat=.7)
        tube([(h[0] - 2, h[1] + 7, s * 21), (h[0] + 8, h[1] - 4, s * 10), (F[0] - 10, 60 + up, s * 8)], .4, "rubber", 5, 6)
    group("body"); y = 66 + up; k = o.get("sharp", 0)
    # hood and tank
    loft([(F[0] + 20, y + 1, 7, 2.4, -14, 3, .2), (F[0] + 10, y + 5, 11, 5, -14, 3, .2), (F[0] - 8, y + 10, 12.6, 7, -10, 3, .2), (F[0] - 26, y + 13, 11, 8, 0, 3, .2), (F[0] - 42, y + 11, 9.6, 8, 8, 3, .2), (F[0] - 54, y + 6, 7, 6, 10, 3, .2)], "body", 7, 28)
    cyl((F[0] - 36, y + 19.4, 0), (F[0] - 36, y + 21.4, 0), 3.2, "dark", sides=24, bevel=.4)
    seat_long([(F[0] - 48, y + 12, 6, 3, 14, 3, .2), (F[0] - 56, y + 10, 9.6, 5, 6, 3.4, .2), (F[0] - 74, y + 8, 12.4, 5.6, 0, 3.8, .2), (F[0] - 96, y + 9, 13, 5.2, -4, 3.8, .2), (F[0] - 112, y + 11.6, 9.6, 3.2, -8, 3.2, .2)])
    # wheel guards: flow out of the bodywork, rise over the tyre, end above its middle
    def wing(c, r, a, x0, x1, y0, kick):
        for s in (-1, 1):
            rows = []
            for q, dy in ((0, 0), (.3, 1.5), (.7, .8), (1, -2.4)):
                x = x0 + (x1 - x0) * q; row = []
                for t in a:
                    arc = (c[0] + math.sin(t) * r * 1.04, c[1] + math.cos(t) * r)
                    base = (c[0] + math.sin(t) * r * .92, max(arc[1], y0 - abs(t) * 9))
                    w = min(1, q * 1.7)
                    row.append((base[0] + (arc[0] - base[0]) * w, base[1] + (arc[1] - base[1]) * w + dy + kick * q * max(0, -t if c is F else t), x * s))
                rows.append(row)
            skin(rows, .7, "body", 6, 6)
            g_ = surface(rows, 1, 0); up_ = lambda u, v: tuple(np.array(g_(u, v)) + (0, 1.5, 0))
            strip(up_, [(.05, .55, .75), (.35, .5, .72), (.7, .55, .7)]); strip(up_, [(.05, .82, .86), (.35, .8, .85), (.7, .8, .84)], "side")
            e = rows[3]; skin([[(p_[0], p_[1] - .2, p_[2] + s * .2) for p_ in e], [(p_[0], p_[1] - 3.2, p_[2] + s * 1.2) for p_ in e]], .6, "dark", 6, 2)
    wing(F, F[1] + 8.5, (.78, .4, 0, -.42, -.86), 9, tf + 3, y + 3, 3 + k)
    wing(R, R[1] + 8.5, (.95, .5, 0, -.45, -.8), 8, tr + 5, y + 2, 3 + k)
    # side skirts between the guards
    for s in (-1, 1): panel(s, [[(F[0] - 26, y + 4, 13), (F[0] - 50, y + 2, 13), (R[0] + 26, y - 1, 13)], [(F[0] - 32, y - 6, 24), (F[0] - 52, y - 9, 20), (R[0] + 32, y - 10, 24)]], "side", nu=6, nv=4)
    for s in (-1, 1):
        panel(s, [[(F[0] - 16, y + 6, 12), (F[0] - 34, y + 7, 12), (F[0] - 52, y + 3, 11)], [(F[0] - 14, y - 5, 16), (F[0] - 32, y - 5, 16), (F[0] - 50, y - 6, 14)], [(F[0] - 18, y - 16, 17), (F[0] - 32, y - 18, 17), (F[0] - 46, y - 16, 15)]], nu=6, nv=5)
        k_ = surface([[(F[0] - 16, y + 6, 12), (F[0] - 34, y + 7, 12), (F[0] - 52, y + 3, 11)], [(F[0] - 14, y - 5, 16), (F[0] - 32, y - 5, 16), (F[0] - 50, y - 6, 14)], [(F[0] - 18, y - 16, 17), (F[0] - 32, y - 18, 17), (F[0] - 46, y - 16, 15)]], s, .7)
        strip(k_, [(.04, .2, .5), (.5, .25, .45), (.96, .3, .4)]); strip(k_, [(.06, .62, .74), (.5, .6, .7), (.9, .56, .62)], "side"); screws(k_, [(.1, .9), (.85, .85)])
        # lamps
        lx = o.get("lamps", 14)
        loft([(F[0] + 10, y - 1, 5.4, 3.8, -20, 2.8, 0), (F[0] + 17, y - 3, 5.6, 3.6, -20, 2.8, 0)], "dark", 3, 20); kit.pieces[-1][0].location.x = s * lx * S
        loft([(F[0] + 16.6, y - 3, 4.8, 2.9, -20, 2.8, 0), (F[0] + 18.2, y - 3.6, 4.4, 2.5, -20, 2.8, 0)], "light", 2, 20); kit.pieces[-1][0].location.x = s * lx * S
        box(R[0] - 25, R[1] + 26 + up * .4, s * 15, 2, 3, 6, 0, "tail", .8)
    # nerf grab bar
    tube([(R[0] + 4, y - 2, -9), (R[0] - 22, y - 1, -12), (R[0] - 30, y + 1, -8), (R[0] - 30, y + 1, 8), (R[0] - 22, y - 1, 12), (R[0] + 4, y - 2, 9)], 1.4, o.get("bumper", "metal2"), 6, 10)

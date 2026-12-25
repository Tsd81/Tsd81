"""Full-size dirt bikes (Varg, Storm Bee, Komodo, YZ, KTM) and their light electric cousins."""
from kit import *
import kit

def fork_line(F, rake, y):
    return F[0] - (y - F[1]) * math.tan(math.radians(rake))

def front_end(o):
    """Fork, clamps, bars, controls, front wheel, plate and lamp."""
    F = o["F"]; rake = o.get("rake", 27); w = o.get("legs", 10.5)
    top = o.get("clamp", 93); low = top - o.get("clampgap", 19)
    at = lambda y, x=0, d=0: (fork_line(F, rake, y) + d * math.cos(math.radians(rake)), y + d * math.sin(math.radians(rake)), x)
    group("fork")
    tr = o.get("tube", 2.9)
    for s in (-1, 1):
        x = s * w
        cyl(at(F[1] + 21, x), at(top + 2.5, x), tr, "fork", bevel=.3)             # outer tube
        cyl(at(F[1] + 19.5, x), at(F[1] + 22, x), tr + .35, "dark", bevel=.3)
        cyl(at(top + 2.4, x), at(top + 3.6, x), tr * .8, "accent", bevel=.3)          # cap
        cyl(at(F[1] + 3, x), at(F[1] + 23, x), tr * .82, "metal")                      # slider
        # axle foot
        plate([at(F[1] + 9, 0, -2)[:2], at(F[1] + 9, 0, 2.2)[:2], at(F[1] + 2, 0, 3)[:2], (F[0] + 2.8, F[1] - 2.6), (F[0] - 2.8, F[1] - 2.6), at(F[1] + 2, 0, -2.6)[:2]], x, 3.6, "metal2", .7)
        # guard
        g = [[at(F[1] + 27, x + s * 1.2, 2.4), at(F[1] + 16, x + s * 1.4, 2.6), at(F[1] + 4, x + s * 1.2, 3.6), (F[0] + 2.5, F[1] - 3, x + s)],
             [at(F[1] + 28, x + s * 3.3, .8), at(F[1] + 16, x + s * 3.5, .8), at(F[1] + 4, x + s * 3.0, .8), (F[0], F[1] - 4.5, x + s * 2.4)],
             [at(F[1] + 27, x + s * 2.8, -2.0), at(F[1] + 16, x + s * 2.8, -2.0), at(F[1] + 4, x + s * 2.4, -2.4), (F[0] - 3, F[1] - 3, x + s * 1.8)]]
        if o.get("guards", True): skin(g, .5, "body", 4, 3)
    # clamps
    for y, t in ((top, 2.6), (low, 3.4)):
        c = at(y); a = -math.radians(rake) 
        for s in (-1, 1): cyl(at(y - t/2, s * w), at(y + t/2, s * w), tr + 1.4, "dark", bevel=.4)
        box(c[0] - 1.6, c[1] - .8, 0, 6.5, t, w * 2, rake * 1, "dark", .7)
    cyl(at(low - 1, 0, -2.2), at(top + 1, 0, -2.2), 2.4, "metal2")
    # bars
    B = o.get("bar", 0); bx = at(top + 5, 0, -1.5)
    for s in (-1, 1): box(bx[0], bx[1], s * 4.5, 4.2, 6.5, 3, rake, "dark", .7)
    hb = (bx[0], bx[1] + 3.6)
    rise = o.get("rise", 10); wide = o.get("bars", 40)
    pts = [(hb[0] - 7.5, hb[1] + rise - .2, -wide), (hb[0] - 5.0, hb[1] + rise, -22), (hb[0] - .6, hb[1] + 1.0, -9), (hb[0], hb[1], -5.5), (hb[0], hb[1], 5.5), (hb[0] - .6, hb[1] + 1.0, 9), (hb[0] - 5.0, hb[1] + rise, 22), (hb[0] - 7.5, hb[1] + rise - .2, wide)]
    tube(pts, 1.35, "fork", 5, 12)
    if o.get("crossbar"): tube([(hb[0] - 2.6, hb[1] + rise * .55, -14), (hb[0] - 2.6, hb[1] + rise * .55, 14)], .7, "metal"); 
    if o.get("pad", True): tube([(hb[0] + .2, hb[1] + 2.0, -8), (hb[0] + .2, hb[1] + 2.4, 0), (hb[0] + .2, hb[1] + 2.0, 8)], [2.4, 2.9, 2.4], "body", 4, 14)
    for s in (-1, 1):
        g0 = np.array((hb[0] - 5.7, hb[1] + rise, s * (wide - 13))); g1 = np.array(pts[0 if s < 0 else -1], float)
        cyl(g0, g1 + (g1 - g0) * .02, 1.75, "rubber", sides=14, bevel=.3)
        for k in range(9): cyl(g0 + (g1 - g0) * (k + .5) / 9, g0 + (g1 - g0) * (k + .72) / 9, 1.95, "rubber", sides=14)
        cyl(g0 - (g1 - g0) * .10, g0, 2.6, "dark", sides=16, bevel=.3)
        # lever and its body
        q = g0 - (g1 - g0) * .32
        box(q[0] + 2.4, q[1] + .2, q[2], 5, 2.6, 3.4, -10, "dark", .8)
        cyl((q[0] + 3.2, q[1] + 1.6, q[2] - s * 1.6), (q[0] + 3.2, q[1] + 2.6, q[2] + s * 1.6), 1.8, "dark", bevel=.4)
        tube([(q[0] + 4.4, q[1], q[2] + s * 1), (q[0] + 6.2, q[1] - .5, q[2] + s * 6), (q[0] + 4.6, q[1] - .9, q[2] + s * 13), (q[0] + 3.4, q[1] - 1, q[2] + s * 17)], [.75, .8, .6, .75], "metal", 4, 8, flat=.7)
    # cables and hose
    tube([(hb[0] + 1, hb[1] + rise - 2, 21), (hb[0] + 9, hb[1] + 1, 14), at(top - 8, 9.5, 5), at(F[1] + 30, w + 1.5, 3), at(F[1] + 8, w + 1.2, -3)], .38, "rubber", 6, 6)
    tube([(hb[0] + 1, hb[1] + rise - 2, -21), (hb[0] + 8, hb[1] + 0, -12), at(top - 7, -5, 4), (at(low)[0] - 7, low, -4)], .38, "rubber", 6, 6)
    # plate, lamp
    n = o.get("nose", "plate")
    p = lambda y, x, d: at(y, x, d)
    if n == "plate":
        skin([[p(top + 12, -9.5, 3.4), p(top + 13, -5, 6.2), p(top + 13.4, 0, 7.4), p(top + 13, 5, 6.2), p(top + 12, 9.5, 3.4)], [p(top + 4, -11.4, 3.2), p(top + 4, -6, 7.0), p(top + 4, 0, 8.6), p(top + 4, 6, 7.0), p(top + 4, 11.4, 3.2)], [p(top - 6, -9.8, 3.6), p(top - 6, -5, 7.0), p(top - 6, 0, 8.4), p(top - 6, 5, 7.0), p(top - 6, 9.8, 3.6)], [p(top - 13, -5.0, 5.0), p(top - 14, -2.6, 6.8), p(top - 14.4, 0, 7.4), p(top - 14, 2.6, 6.8), p(top - 13, 5.0, 5.0)]], .55, "body", 4, 5)
    elif n == "lamp":
        skin([[p(top + 12, -7, 4.6), p(top + 14, 0, 7.6), p(top + 12, 7, 4.6)], [p(top + 5, -11, 4.4), p(top + 6, 0, 10.0), p(top + 5, 11, 4.4)], [p(top - 5, -10.5, 4.6), p(top - 5, 0, 10.6), p(top - 5, 10.5, 4.6)], [p(top - 15, -6, 5.4), p(top - 17, 0, 8.6), p(top - 15, 6, 5.4)]], .7, "body", 6, 5)
        c = p(top - 1.5, 0, 10.4); e = p(top - 1.5, 0, 12.0)
        loft([(c[0], c[1], 7.2, 4.2, 0, 3.2, 0), (e[0], e[1], 6.6, 3.7, 0, 3.2, 0)], "dark", 2)
        c = p(top - 1.5, 0, 12.0); e = p(top - 1.5, 0, 12.5)
        for s in (-1, 1): ball(c[0], c[1], s * 2.9, 1.1, 2.7, 2.6, "light", 16)
    elif n == "round":
        c = p(top - 2, 0, 5); e = p(top - 2, 0, 14)
        cyl(c, e, 5, "dark", r2=7.6, sides=28, bevel=.6); ball(e[0], e[1], 0, 1.6, 6.8, 6.8, "light", 24)
        for s in (-1, 1): tube([p(top - 2, s * w, 0), p(top - 2, s * 7.4, 10)], .8, "dark")
    # front fender
    if o.get("fender", True):
        fy = low - 3.4; ff = at(low)[0]
        L = o.get("fenderlen", 1.0)
        rows = []
        for x, dy, k in ((-1, -3.6, .93), (-.9, -.9, .97), (-.35, .2, 1), (0, 1.0, 1.02), (.35, .2, 1), (.9, -.9, .97), (1, -3.6, .93)):
            rows.append([(ff - 25 * L * k, fy - 12 + dy, x * 5.4), (ff - 11, fy - 2.0 + dy, x * 7.0), (ff + 10, fy + 2.0 + dy, x * 8.8), (ff + 32 * L * k, fy + 1.4 + dy * .7, x * 7.8), (ff + 47 * L * k, fy - 2.6 + dy * .4, x * 5.2), (ff + 54 * L * k, fy - 5.8 + dy * .1, x * 2.6)])
        skin(rows, .55, "body", 6, 3)
    group("front")
    cyl((F[0], F[1], -w - 3), (F[0], F[1], w + 3), 1.25, "metal2")
    disc(F, o.get("fdisc", 13.5), -6.6)
    group("fork")
    a = F[1] + 9; c = at(a, -7.2, -9.5)
    box(c[0] - 1, c[1], -7.2, 5, 10.5, 5.4, rake, "dark", 1.0)

def rear_arm(o):
    R, P = o["R"], o["pivot"]; w = o.get("armw", 9.5)
    group("rear")
    hr = o.get("armh", 3.6)
    for s in (-1, 1):
        plate([(P[0] + 3, P[1] + hr), (P[0] - 14, P[1] + hr + 1.4), (R[0] + 16, R[1] + hr + .6), (R[0] + 4, R[1] + 3.6), (R[0] - 7, R[1] + 3.2), (R[0] - 8, R[1] - 2.6), (R[0] + 5, R[1] - 3.4), (R[0] + 20, R[1] - hr + .2), (P[0] - 14, P[1] - hr - 1.4), (P[0] + 3, P[1] - hr)], s * w, 3.2, o.get("armzone", "metal2"), .9)
        box(R[0] - 5.5, R[1], s * (w + .2), 5.5, 4.4, 3.8, 0, "dark", .6)
        cyl((R[0], R[1], s * (w + 1)), (R[0], R[1], s * (w + 3)), 1.9, "metal", sides=6, bevel=.2)
    box(P[0] - 16, P[1] + .3, 0, 9, 6.4, w * 2 - 2, 4, o.get("armzone", "metal2"), 1.4)
    cyl((R[0], R[1], -w - 2), (R[0], R[1], w + 2), 1.2, "metal2")
    disc(R, o.get("rdisc", 11), 6.4)
    box(R[0] + 11.5, R[1] + 6.5, 6.4, 8, 6, 5, 25, "dark", 1.0)
    # sprocket, chain, guide
    S2 = o.get("sprocket", (P[0] + 7, P[1] + .5)); r2 = o.get("rs", 10.5)
    sprocket(R, r2, -7.2, "accent2"); chain(R, r2 - .3, S2, o.get("fs", 3.6), -7.2)
    plate([(R[0] + 16, R[1] - 3), (R[0] + 23, R[1] - 2.5), (R[0] + 24, R[1] - 8.5), (R[0] + 20, R[1] - 10.5), (R[0] + 15, R[1] - 8.5)], -7.2, 3, "dark", .6)

def shock(a, b, r=3.6, res=True):
    group("body")
    A, B = np.array(a, float), np.array(b, float); d = B - A
    cyl(A, A + d * .45, 2.4, "metal2", bevel=.3); cyl(A + d * .4, B, 1.0, "metal")
    cyl(A + d * .10, A + d * .14, r + .5, "dark", bevel=.2); cyl(A + d * .84, A + d * .88, r + .5, "dark", bevel=.2)
    spring(A + d * .14, A + d * .84, r, 7, .62)
    if res: cyl(A + d * .02 + (5, 0, 4), A + d * .38 + (5, 0, 4), 2.2, "metal2", bevel=.5)

def peg(P, w=11):
    group("body")
    for s in (-1, 1):
        box(P[0], P[1], s * (w + 2), 4, 3, 5, 0, "metal2", .5)
        box(P[0], P[1] + .6, s * (w + 9), 5.4, 1.6, 10, 0, "metal2", .3)
        for k in range(4):
            for q in (-1, 1): box(P[0] + q * 2.2, P[1] + 1.8, s * (w + 5.4 + k * 2.5), .8, 1.3, .9, 0, "metal2", 0)

def seat_long(path, zone="seat"):
    loft(path, zone, 6, 28)

def panel(side, rows, zone="body", thick=.55, nu=6, nv=4, bevel=0):
    """rows of (f, y, x) for the right side; side -1 mirrors."""
    return skin([[(f, y, x * side) for f, y, x in r] for r in rows], thick, zone, nu, nv, bevel)

def fullsize(o):
    """Motocross plastics: seat, tail, side plates, shrouds, frame."""
    R, F, P = o["R"], o["F"], o["pivot"]
    kind = o.get("tyres", "knob")
    group("front")
    if o.get("sumo"):
        tyre(F, 30.5, 12, 21.6, "street"); cast(F, 21.6, 8.8, 5) if o.get("cast") else spoked(F, 21.6, 9.0)
        group("rear"); tyre(R, 31.5, 15.5, 21.6, "street"); cast(R, 21.6, 12, 5) if o.get("cast") else spoked(R, 21.6, 12.5)
    else:
        tyre(F, 35.2, 8.6, 26.7, "knob"); spoked(F, 26.7, 4.8, 3.2)
        group("rear"); tyre(R, 34.2, 11.5, 24.1, "knob"); spoked(R, 24.1, 6.2, 4.2)
    front_end(o); rear_arm(o)
    group("body")
    hx = fork_line(F, o.get("rake", 27), 84) - 3
    # frame: perimeter spars, down tube, cradle, subframe
    for s in (-1, 1):
        tube([(hx - 1, 86, s * 3), (hx - 13, 80, s * 9.5), (P[0] + 16, 67, s * 11), (P[0] + 3, 53, s * 10.6), (P[0], P[1] + 8, s * 10.2), (P[0] + 1, P[1] - 7, s * 9)], [3.6, 4.0, 3.9, 3.9, 4.2, 3.0], "frame", 6, 14, flat=.5)
        tube([(hx + 1, 74, s * 2), (hx - 1, 56, s * 4.6), (hx - 8, 34, s * 7), (hx - 16, 27.5, s * 8), (P[0] + 12, 26.5, s * 8.4), (P[0] + 1, P[1] - 7, s * 8.6)], 1.9, "frame", 6, 12)
        tube([(P[0] + 8, 70, s * 8), (P[0] - 14, 78, s * 7), (P[0] - 44, 86, s * 5)], 1.25, "frame", 4, 10)
        tube([(P[0] + 1, 53, s * 9), (P[0] - 14, 66, s * 8), (P[0] - 38, 83.5, s * 5.4)], 1.15, "frame", 4, 10)
    cyl(at_head(F, o, 70), at_head(F, o, 91), 3.6, "frame", bevel=.4)
    shock((P[0] - 3, 74, 0), (P[0] - 7, P[1] + 1, 0))
    peg((P[0] + 1, P[1] - 8.5))
    # tail
    T = o.get("tail", 1.0)
    # seat: long, flat and narrow, climbs the tank towards the bars
    seat_long([(hx - 12, 96.6, 3.2, 1.6, 22, 2.4, .3), (hx - 20, 95.4, 5.0, 3.6, 12, 2.6, .3), (hx - 34, 92.8, 6.6, 5.2, 5, 3, .3), (hx - 54, 91.4, 8.2, 5.4, 0, 3.4, .3), (hx - 74, 91.8, 8.6, 5.0, -3, 3.6, .3), (hx - 90, 93.4, 7.2, 3.8, -7, 3.2, .3), (hx - 99, 95.0, 4.6, 2.0, -10, 2.8, .3)])
    b = hx - 74
    # rear fender: starts under the seat, thin blade that kicks up
    rows = []
    for x, dy in ((-1, -6.2), (-.93, -2.2), (-.6, 0), (0, .8), (.6, 0), (.93, -2.2), (1, -6.2)):
        rows.append([(b + 6, 88.6 + dy, x * 8.6), (b - 16, 90.0 + dy * .9, x * 8.8), (b - 34 * T, 94.2 + dy * .62, x * 7.6), (b - 50 * T, 99.6 + dy * .3, x * 5.8), (b - 57 * T, 102.4 + dy * .12, x * 4.2)])
    skin(rows, .5, "body", 6, 3)
    if o.get("taillight", True): box(b - 47 * T, 96.6, 0, 3, 2.2, 7, 22, "tail", .8)
    if o.get("platehang"):
        plate([(b - 40, 93), (b - 50, 82), (b - 54, 74), (b - 52, 73.4), (b - 47, 81), (b - 37, 91)], 0, 9, "dark", .6)
    for s in (-1, 1):
        # side plate: a kite, long edge under the seat, point down at the frame
        panel(s, [[(b + 34, 88.4, 8.6), (b + 14, 88.8, 10.2), (b - 8, 89.8, 10.6), (b - 30, 92.0, 9.0)],
                  [(b + 30, 82, 11.4), (b + 12, 81.0, 12.8), (b - 6, 83.0, 12.4), (b - 24, 87.0, 10.4)],
                  [(b + 25, 72, 12.6), (b + 12, 70.0, 13.4), (b - 1, 73.0, 12.8), (b - 14, 80.0, 11.2)],
                  [(b + 21, 62, 12.0), (b + 13, 59.4, 12.6), (b + 5, 62.4, 12.4), (b - 3, 70.0, 11.4)]], nu=5, nv=4)
        # raised number field on it
        panel(s, [[(b + 23, 84.6, 12.0), (b + 8, 85.2, 12.9), (b - 12, 86.4, 12.2)], [(b + 21, 77.0, 13.2), (b + 9, 76.4, 13.9), (b - 6, 78.4, 13.2)], [(b + 18, 69.4, 13.4), (b + 11, 67.8, 13.9), (b + 2, 70.4, 13.4)]], "accent2", .45, 5, 4)
        # shroud: sharp blade, high at the tank, long point forward, tail tucked into the side plate
        if o.get("shroud", "blade") == "blade":
            panel(s, [[(hx - 44, 87.6, 8.2), (hx - 26, 90.6, 9.2), (hx - 10, 92.6, 10.6), (hx - 1, 92.6, 12.0)],
                      [(hx - 46, 82.4, 10.2), (hx - 26, 84.0, 12.0), (hx - 7, 84.4, 14.6), (hx + 6, 83.0, 16.4)],
                      [(hx - 45, 77.2, 11.2), (hx - 27, 75.6, 13.0), (hx - 8, 73.0, 16.0), (hx + 12.5, 70.0, 18.2)],
                      [(hx - 40, 72.0, 11.2), (hx - 27, 67.0, 12.6), (hx - 13, 61.0, 15.0), (hx - 2, 57.0, 16.4)]], nu=7, nv=5)
            # crease line and dark lower fin
            panel(s, [[(hx - 33, 79.4, 12.7), (hx - 14, 78.0, 15.6), (hx + 8, 77.6, 18.3)], [(hx - 33, 77.4, 12.9), (hx - 14, 75.0, 15.9), (hx + 8.6, 73.6, 18.6)]], "accent2", .5, 6, 2)
            panel(s, [[(hx - 25, 69.6, 13.3), (hx - 12, 66.6, 15.7), (hx + 5, 65.0, 17.9)], [(hx - 24, 66.6, 13.0), (hx - 14, 62.0, 15.1), (hx - 1, 58.4, 16.9)]], "dark", .5, 6, 3)
            # radiator behind it
            box(hx - 1.5, 71, s * 10.6, 3.2, 27, 9, 14, "metal2", .5)
            for k in range(9): box(hx - .6 + (k - 4) * -.75, 60.8 + k * 2.6, s * 10.6, 3.6, .5, 8.6, 14, "dark", 0)
    # tank cover between the shrouds
    skin([[(hx - 40, 88.5, -8), (hx - 22, 91.6, -9), (hx - 8, 93.0, -10), (hx + 0, 92.6, -11)], [(hx - 40, 92, 0), (hx - 22, 95.4, 0), (hx - 9, 97.2, 0), (hx - 2, 96.2, 0)], [(hx - 40, 88.5, 8), (hx - 22, 91.6, 9), (hx - 8, 93.0, 10), (hx + 0, 92.6, 11)]], .5, "body", 6, 6)
    group("body")

def at_head(F, o, y):
    r = math.radians(o.get("rake", 27))
    f = fork_line(F, o.get("rake", 27), y) - 2.4
    return (f, y, 0)

def varg(o):
    fullsize(o)
    P = o["pivot"]; F = o["F"]; hx = fork_line(F, 27, 84) - 3
    # battery: tall magnesium case with a honeycomb window
    case = [(hx - 9, 77), (hx - 8, 60), (hx - 11, 42), (hx - 17, 32), (hx - 26, 30), (P[0] + 24, 31), (P[0] + 17, 40), (P[0] + 13, 54), (P[0] + 18, 66), (hx - 24, 79)]
    plate(case, 0, 20, "dark", 2.2, 3, seg=3)
    inner = [(hx - 12.5, 70), (hx - 12, 58), (hx - 15, 44), (hx - 20, 37), (hx - 27, 36), (P[0] + 23, 42), (P[0] + 20, 54), (P[0] + 24, 62), (hx - 24, 71)]
    for s in (-1, 1):
        plate(inner, s * 10.3, .9, "metal2", .35, 3)
        # ribs of the honeycomb
        items = []
        poly = inner
        def inside(f, y):
            c = False
            for i in range(len(poly)):
                (a, b), (p, q) = poly[i], poly[i-1]
                if (b > y) != (q > y) and f < (p - a) * (y - b) / (q - b) + a: c = not c
            return c
        for i in range(-10, 12):
            for j in range(-10, 12):
                f = hx - 26 + i * 4.4 + (j % 2) * 2.2; y = 54 + j * 3.8
                if all(inside(f + a, y + b) for a, b in ((2, 0), (-2, 0), (0, 2), (0, -2))):
                    cyl((f, y, s * 10.6), (f, y, s * 11.2), 1.9, "dark", sides=6, bevel=.15)
    # motor and gear case under it
    m = (P[0] + 15, P[1] - 2)
    cyl((m[0], m[1], -9.5), (m[0], m[1], 10.5), 10.2, "dark", sides=36, bevel=1.4)
    for s in (-1, 1): cyl((m[0], m[1], s * 10), (m[0], m[1], s * 11.8), 7.6, "metal2", sides=32, bevel=.8); cyl((m[0], m[1], s * 11.6), (m[0], m[1], s * 12.4), 3, "accent", sides=6, bevel=.3)
    for k in range(10): 
        t = math.radians(200 + k * 13); box(m[0] + math.sin(t) * 10.4, m[1] + math.cos(t) * 10.4, 0, .7, 2.6, 17, 0, "dark", 0)
    cyl((P[0] + 7, P[1] + .5, -8.6), (P[0] + 7, P[1] + .5, -6), 3.6, "metal")
    tube([(m[0] + 6, m[1] + 9, 10), (hx - 18, 34, 12), (hx - 6, 48, 9), (hx - 1, 60, 7)], .9, "dark", 5, 8)
    # skid plate
    skin([[(hx - 3, 40, -6), (hx - 13, 27, -7.5), (P[0] + 12, 24.6, -7.5), (P[0] + 3, 27, -6.5)], [(hx - 1, 39, 0), (hx - 12, 25.4, 0), (P[0] + 12, 23, 0), (P[0] + 3, 26, 0)], [(hx - 3, 40, 6), (hx - 13, 27, 7.5), (P[0] + 12, 24.6, 7.5), (P[0] + 3, 27, 6.5)]], .7, "dark", 6, 4)
    # phone on the bars
    box(hx - 9, 106, 0, 8, 1.2, 15, 28, "dark", .5); box(hx - 9.4, 106.8, 0, 7, .4, 13.6, 28, "screen", .1)

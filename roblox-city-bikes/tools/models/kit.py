"""Modelling kit for the vehicles. Units: centimetres. Points are (forward, up, right).
Every piece belongs to a zone (what colour it takes) and a group (what it moves with)."""
import bpy, bmesh, math
import numpy as np
from mathutils import Vector, Matrix

S = 0.01  # cm to blender metres
pieces = []  # (object, zone, group)
state = {"group": "body"}
marks = {"tyres": [], "pegs": []}
import os
D = float(os.environ.get("DETAIL", 1))  # below 1: fewer sides and steps, for the game

def few(n, low=5): return n if D >= 1 else max(low, int(round(n * D)))

def v(p):
    f, y, x = (list(p) + [0])[:3]
    return Vector((x * S, f * S, y * S))

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pieces.clear(); marks["tyres"].clear(); marks["pegs"].clear()
    state["group"] = "body"

def group(name): state["group"] = name

def _obj(bm, zone, smooth=True, bevel=0, seg=2, angle=35):
    mesh = bpy.data.meshes.new("m")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh); bm.free()
    ob = bpy.data.objects.new("o", mesh)
    bpy.context.scene.collection.objects.link(ob)
    if bevel and (D >= 1 or bevel >= 1.2):
        m = ob.modifiers.new("b", "BEVEL"); m.width = bevel * S; m.segments = seg if D >= 1 else 1
        m.limit_method = "ANGLE"; m.angle_limit = math.radians(30)
        m.harden_normals = False
    for p in mesh.polygons: p.use_smooth = smooth
    ob["angle"] = angle
    pieces.append((ob, zone, state["group"]))
    return ob

def spline(points, steps, closed=False):
    """Catmull-Rom through the points (any dimension)."""
    P = [np.array(p, float) for p in points]
    n = len(P)
    if n < 3 and not closed:
        return [P[0] + (P[-1] - P[0]) * t for t in np.linspace(0, 1, steps + 1)]
    out = []
    count = n if closed else n - 1
    for i in range(count):
        if closed: a, b, c, d = P[(i-1) % n], P[i], P[(i+1) % n], P[(i+2) % n]
        else:
            b, c = P[i], P[i+1]
            a = P[i-1] if i else 2*b - c
            d = P[i+2] if i + 2 < n else 2*c - b
        # centripetal parameters keep tight corners clean
        def k(p, q): return max(np.linalg.norm(q - p) ** 0.5, 1e-4)
        t0 = 0; t1 = t0 + k(a, b); t2 = t1 + k(b, c); t3 = t2 + k(c, d)
        for s in range(steps):
            t = t1 + (t2 - t1) * s / steps
            A1 = (t1-t)/(t1-t0)*a + (t-t0)/(t1-t0)*b
            A2 = (t2-t)/(t2-t1)*b + (t-t1)/(t2-t1)*c
            A3 = (t3-t)/(t3-t2)*c + (t-t2)/(t3-t2)*d
            B1 = (t2-t)/(t2-t0)*A1 + (t-t0)/(t2-t0)*A2
            B2 = (t3-t)/(t3-t1)*A2 + (t-t1)/(t3-t1)*A3
            out.append((t2-t)/(t2-t1)*B1 + (t-t1)/(t2-t1)*B2)
    if not closed: out.append(P[-1])
    return out

def mirror(fn, *a, **k):
    for side in (1, -1): fn(side, *a, **k)

def tube(points, radius, zone="metal", steps=5, sides=10, smooth=True, caps=True, flat=1.0):
    """Round tube through points. radius: a number or one per point. flat < 1 squashes it sideways."""
    if np.isscalar(radius): radius = [radius] * len(points)
    if D < 1: sides = max(4 if max(radius) < 1 else 5, few(sides, 4)) if max(radius) < 4 else few(sides, 7); steps = few(steps, 2)
    pts = [tuple((list(p) + [0])[:3]) + (r,) for p, r in zip(points, radius)]
    path = spline(pts, steps) if smooth and len(pts) > 2 else [np.array(p, float) for p in pts]
    bm = bmesh.new()
    rings, up = [], None
    C = [v(p[:3]) for p in path]
    for i, p in enumerate(path):
        d = (C[min(i+1, len(C)-1)] - C[max(i-1, 0)]).normalized()
        if up is None:
            up = Vector((1, 0, 0)) if abs(d.x) < 0.9 else Vector((0, 0, 1))
        up = (up - d * up.dot(d)).normalized()
        side = d.cross(up)
        rings.append([bm.verts.new(C[i] + (up * math.cos(a) * flat + side * math.sin(a)) * p[3] * S)
                      for a in np.linspace(0, 2*math.pi, sides, endpoint=False)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            bm.faces.new((a[i], a[(i+1) % sides], b[(i+1) % sides], b[i]))
    if caps:
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    return _obj(bm, zone)

def cyl(a, b, r, zone="metal", r2=None, sides=20, bevel=0.0):
    r2 = r if r2 is None else r2
    if D < 1: sides = few(sides, 5 if r < 1.5 else 8 if r < 4 else 12)
    bm = bmesh.new()
    A, B = v(a), v(b)
    d = (B - A).normalized()
    up = Vector((1, 0, 0)) if abs(d.x) < 0.9 else Vector((0, 0, 1))
    up = (up - d * up.dot(d)).normalized(); side = d.cross(up)
    rings = [[bm.verts.new(c + (up * math.cos(t) + side * math.sin(t)) * q * S) for t in np.linspace(0, 2*math.pi, sides, endpoint=False)] for c, q in ((A, r), (B, r2))]
    for i in range(sides):
        bm.faces.new((rings[0][i], rings[0][(i+1) % sides], rings[1][(i+1) % sides], rings[1][i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[1])
    return _obj(bm, zone, bevel=bevel, seg=2)

def lathe(center, profile, zone, sides=40, closed=True, axis="x", tilt=None):
    """Turn a profile [(radius, across)] around the axle."""
    if D < 1: sides = few(sides, 14)
    bm = bmesh.new()
    c = v(center)
    rings = []
    for r, x in profile:
        rings.append([bm.verts.new(c + Vector((x * S, math.sin(t) * r * S, math.cos(t) * r * S))) for t in np.linspace(0, 2*math.pi, sides, endpoint=False)])
    n = len(rings)
    for k in range(n if closed else n - 1):
        a, b = rings[k], rings[(k+1) % n]
        for i in range(sides):
            bm.faces.new((a[i], a[(i+1) % sides], b[(i+1) % sides], b[i]))
    ob = _obj(bm, zone)
    if tilt is not None: ob.data.transform(tilt)
    return ob

def plate(outline, x, thick, zone, bevel=0.3, steps=0, holes=(), seg=2, angle=35):
    """Flat outline [(f, y)] extruded across the bike, centred on x."""
    if D < 1 and steps: steps = few(steps, 2)
    pts = spline(outline, steps, True) if steps else outline
    def solid(points, w):
        bm = bmesh.new()
        a = [bm.verts.new(v((p[0], p[1], x - w/2))) for p in points]
        b = [bm.verts.new(v((p[0], p[1], x + w/2))) for p in points]
        n = len(a)
        bm.faces.new(a); bm.faces.new(b)
        for i in range(n): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
        return bm
    ob = _obj(solid(pts, thick), zone, angle=angle)
    for h in holes:
        cut = _obj(solid(h, thick * 3 + 10), zone); pieces.pop()
        m = ob.modifiers.new("cut", "BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"; m.solver = "EXACT"
        cut.hide_render = True; cut["cut"] = 1
    if bevel and (D >= 1 or bevel >= 1.2):
        m = ob.modifiers.new("b", "BEVEL"); m.width = bevel * S; m.segments = seg if D >= 1 else 1; m.limit_method = "ANGLE"; m.angle_limit = math.radians(30)
    return ob

def circle(f, y, r, n=20):
    return [(f + math.sin(t) * r, y + math.cos(t) * r) for t in np.linspace(0, 2*math.pi, n, endpoint=False)]

def skin(grid, thick, zone, nu=6, nv=4, bevel=0.0, angle=50):
    """Smooth thin panel through a grid of control points [row][column] = (f, y, x)."""
    if D < 1: nu, nv = few(nu, 2), few(nv, 2)
    rows = [spline(r, nu) for r in grid]
    cols = [spline([r[i] for r in rows], nv) for i in range(len(rows[0]))]
    bm = bmesh.new()
    V = [[bm.verts.new(v(p)) for p in c] for c in cols]
    for a, b in zip(V, V[1:]):
        for i in range(len(a) - 1):
            bm.faces.new((a[i], a[i+1], b[i+1], b[i]))
    ob = _obj(bm, zone, angle=angle)
    m = ob.modifiers.new("s", "SOLIDIFY"); m.thickness = thick * S; m.offset = 0
    if bevel:
        m = ob.modifiers.new("b", "BEVEL"); m.width = bevel * S; m.segments = 2; m.limit_method = "ANGLE"; m.angle_limit = math.radians(50)
    return ob

def loft(rings, zone, steps=5, sides=24, power=2.6, cap=True, angle=50):
    """Closed body. rings: (f, y, half width, half height, tilt degrees, power, flat bottom 0..1)."""
    R = [tuple(r) + (0, power, 0)[len(r) - 4:] if len(r) < 7 else tuple(r) for r in rings]
    if D < 1: sides, steps = few(sides, 12), few(steps, 2)
    path = spline(R, steps)
    bm = bmesh.new(); V = []
    for f, y, w, h, tilt, pw, flat in path:
        ring = []
        for t in np.linspace(0, 2*math.pi, sides, endpoint=False):
            c, s = math.cos(t), math.sin(t)
            e = 2 / max(pw, 1.2)
            x = math.copysign(abs(c) ** e, c) * w
            z = math.copysign(abs(s) ** e, s) * h
            if z < 0: z *= 1 - flat
            a = math.radians(tilt)
            ring.append(bm.verts.new(v((f - math.sin(a) * z, y + math.cos(a) * z, x))))
        V.append(ring)
    for a, b in zip(V, V[1:]):
        for i in range(sides): bm.faces.new((a[i], a[(i+1) % sides], b[(i+1) % sides], b[i]))
    if cap: bm.faces.new(V[0]); bm.faces.new(V[-1])
    return _obj(bm, zone, angle=angle)

def box(f, y, x, long, high, wide, tilt=0, zone="dark", bevel=0.4, seg=2):
    bm = bmesh.new()
    a = math.radians(tilt)
    c = {}
    for i in (-1, 1):
        for j in (-1, 1):
            for k in (-1, 1):
                df, dy = i * long / 2, j * high / 2
                c[i, j, k] = bm.verts.new(v((f + df * math.cos(a) - dy * math.sin(a), y + df * math.sin(a) + dy * math.cos(a), x + k * wide / 2)))
    for q in (((-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1)), ((-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)), ((-1,-1,-1),(-1,-1,1),(-1,1,1),(-1,1,-1)),
              ((1,-1,-1),(1,-1,1),(1,1,1),(1,1,-1)), ((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1)), ((-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1))):
        bm.faces.new([c[p] for p in q])
    return _obj(bm, zone, bevel=bevel, seg=seg)

def ball(f, y, x, rf, ry, rx, zone, sides=20):
    if D < 1: sides = few(sides, 8)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=sides, v_segments=max(8, sides // 2), radius=1)
    for q in bm.verts: q.co = v((f, y, x)) + Vector((q.co.x * rx, q.co.y * rf, q.co.z * ry)) * S
    return _obj(bm, zone)

def blocks(items, zone, taper=0.82):
    """Many small blocks in one mesh. items: matrix (local x across, y along, z out), size."""
    bm = bmesh.new()
    for m, (sx, sy, sz) in items:
        q = [bm.verts.new(m @ Vector((i * sx/2 * (taper if k else 1) * S, j * sy/2 * (taper if k else 1) * S, k * sz * S))) for k in (0, 1) for i, j in ((-1,-1),(1,-1),(1,1),(-1,1))]
        bm.faces.new(q[4:])
        for i in range(4): bm.faces.new((q[i], q[(i+1) % 4], q[4+(i+1) % 4], q[4+i]))
    return _obj(bm, zone, smooth=False)

# ---- Wheels -----------------------------------------------------------------------------------
def tyre(c, R, width, rim, kind="knob", sides=48):
    """R: outside radius, rim: rim radius, width: tyre width."""
    marks["tyres"].append((tuple(c), R, width, rim, kind, state["group"]))
    w = width / 2; h = R - rim
    knob = {"knob": 1.3, "trail": 0.9, "atv": 1.8, "quad": 1.1}.get(kind, 0)
    r = R - knob
    flat = {"street": 0.16, "atv": 0.03, "quad": 0.03, "scoot": 0.1}.get(kind, 0.10)
    prof = []
    for x, k in ((-.66, 0), (-.86, .12), (-1.0, .36), (-1.0, .56), (-.88, .78), (-.62, .92), (-.32, .985), (0, 1), (.32, .985), (.62, .92), (.88, .78), (1.0, .56), (1.0, .36), (.86, .12), (.66, 0), (0, .06)):
        if kind in ("atv", "quad"): k = k if k < .7 else {.78: .9, .92: .97, .985: 1, 1: 1}[k]
        prof.append((rim + (r - rim) * k, x * w))
    lathe(c, prof if D >= 1 else [prof[i] for i in (0, 2, 3, 5, 7, 9, 11, 12, 14)], "rubber", sides)
    C = v(c)
    items = []
    def surf(x):
        xs = [p[1] / w for p in prof[4:11]]; ks = [p[0] for p in prof[4:11]]
        return float(np.interp(x, xs, ks))
    def put(t, x, sx, sy, sz):
        lean = {True: 0}.get(abs(x) < .1, math.copysign(min(abs(x) ** 1.6 * 58, 62), x))
        if kind in ("atv", "quad"): lean = math.copysign(38, x) if abs(x) > .75 else 0
        m = Matrix.Translation(C) @ Matrix.Rotation(-t, 4, "X") @ Matrix.Translation(Vector((x * w * S, 0, (surf(x) - .25) * S))) @ Matrix.Rotation(math.radians(lean), 4, "Y")
        items.append((m, (sx, sy, sz + .25)))
    if kind == "knob":
        n = 36 if D >= 1 else 26
        for i in range(n):
            t = i / n * 2 * math.pi; d = math.pi / n
            if i % 2: put(t, -.2, w * .3, 2.2, knob); put(t, .2, w * .3, 2.2, knob)
            else: put(t, 0, w * .42, 2.4, knob)
            for s in (-1, 1):
                put(t + d * (i % 2), s * .56, w * .27, 2.3, knob); 
                put(t + d * (1 - i % 2), s * .86, w * .22, 2.5, knob * .9)
    elif kind == "trail":
        n = 40 if D >= 1 else 26
        for i in range(n):
            t = i / n * 2 * math.pi; d = math.pi / n
            put(t, .0, w * .34, 2.6, knob)
            for s in (-1, 1): put(t + d, s * .42, w * .3, 2.8, knob); put(t, s * .78, w * .26, 2.6, knob)
    elif kind == "atv":
        n = 18
        for i in range(n):
            t = i / n * 2 * math.pi; d = math.pi / n
            for s in (-1, 1):
                q = t + (d if s > 0 else 0)
                put(q, s * .22, w * .42, 2.6, knob); put(q + .05, s * .58, w * .36, 2.6, knob); put(q + .1, s * .9, w * .26, 3.2, knob)
    elif kind == "quad":                                                          # low, closely spaced blocks of a sport quad tyre
        n = 22
        for i in range(n):
            t = i / n * 2 * math.pi; d = math.pi / n
            for s in (-1, 1): q = t + (d if s > 0 else 0); put(q, s * .2, w * .3, 3.4, knob); put(q + d, s * .56, w * .32, 3.2, knob); put(q + .04, s * .9, w * .24, 3.6, knob)
    if items: blocks(items, "rubber")

def spoked(c, rim, width, hub=3.6, hubw=11, n=36):
    """Rim, hub and crossed wire spokes."""
    w = width / 2
    lathe(c, [(rim + .9, -w), (rim + .9, -w + .5), (rim - .5, -w * .72), (rim - .9, -w * .3), (rim - .9, w * .3), (rim - .5, w * .72), (rim + .9, w - .5), (rim + .9, w), (rim - .5, w * .98), (rim - 1.9, w * .45), (rim - 1.9, -w * .45), (rim - .5, -w * .98)], "rims", 56)
    h = hubw / 2
    lathe(c, [(1.2, -h), (hub, -h), (hub, -h + 1), (hub * .72, -h + 1.8), (hub * .62, 0), (hub * .72, h - 1.8), (hub, h - 1), (hub, h), (1.2, h)], "metal2", 24)
    bm = bmesh.new(); C = v(c)
    def ray(a, b, r=.17):
        d = (b - a).normalized(); up = Vector((1, 0, 0)); up = (up - d * up.dot(d)).normalized(); s = d.cross(up)
        q = [[bm.verts.new(p + (up * math.cos(t) + s * math.sin(t)) * r * S) for t in (0, 2.094, 4.189)] for p in (a, b)]
        for i in range(3): bm.faces.new((q[0][i], q[0][(i+1) % 3], q[1][(i+1) % 3], q[1][i]))
    for i in range(n):
        side = 1 if i % 2 else -1; cross = .75 if i % 4 < 2 else -.75
        t = i / n * 2 * math.pi
        a = C + Vector((side * (h - .5) * S, math.sin(t + cross) * hub * S, math.cos(t + cross) * hub * S))
        b = C + Vector((side * w * .12 * S, math.sin(t) * (rim - 1.7) * S, math.cos(t) * (rim - 1.7) * S))
        ray(a, b)
    _obj(bm, "metal")

def cast(c, rim, width, arms=5, hub=4.2, hubw=11, y=True, thick=2.4):
    w = width / 2
    lathe(c, [(rim + .9, -w), (rim + .9, -w + .6), (rim - .4, -w * .74), (rim - .8, 0), (rim - .4, w * .74), (rim + .9, w - .6), (rim + .9, w), (rim - .8, w * .98), (rim - 2.2, w * .5), (rim - 2.2, -w * .5), (rim - .8, -w * .98)], "rims", 56)
    h = hubw / 2
    lathe(c, [(1.2, -h), (hub, -h), (hub, h), (1.2, h)], "rims", 28)
    for i in range(arms):
        t = i / arms * 2 * math.pi
        def at(r, a): return (c[0] + math.sin(t + a) * r, c[1] + math.cos(t + a) * r, (list(c) + [0])[2])
        if y:
            m = (hub + rim) * .48
            tube([at(hub - 1, 0), at(m, 0)], thick * .62, "rims", sides=8)
            for s in (-1, 1): tube([at(m - 1.5, 0), at(m + 2.5, s * .10), at(rim - 1, s * .30)], [thick * .5, thick * .46, thick * .5], "rims", steps=3, sides=8)
        else:
            for s in (-1, 1): tube([at(hub - 1, s * .3), at(rim - 1, s * .10)], thick * .46, "rims", sides=8)

def disc(c, r, x, thick=.4, zone="disc", inner=.62, holes=12):
    p = (c[0], c[1], x)
    lathe(p, [(r * inner, -thick/2), (r, -thick/2), (r, thick/2), (r * inner, thick/2)], zone, 48)
    for i in range(6):
        t = i / 6 * 2 * math.pi
        tube([(c[0] + math.sin(t) * 3, c[1] + math.cos(t) * 3, x), (c[0] + math.sin(t + .35) * r * .68, c[1] + math.cos(t + .35) * r * .68, x)], .75, "metal2", sides=6, flat=.35)
    bm = bmesh.new(); C = v(p)
    n = 24 if D >= 1 else 0
    for i in range(n):
        t = i / 24 * 2 * math.pi; q = r * (.73 if i % 2 else .88)
        for s in (-1, 1):
            m = C + Vector((s * (thick/2 + .02) * S, math.sin(t) * q * S, math.cos(t) * q * S))
            f = [bm.verts.new(m + Vector((0, math.sin(a), math.cos(a))) * .42 * S) for a in np.linspace(0, 2*math.pi, 8, endpoint=False)]
            bm.faces.new(f if s < 0 else f[::-1])
    if n: _obj(bm, "dark", smooth=False)
    else: bm.free()

def chain(a, ra, b, rb, x, zone="metal"):
    """Chain around two sprockets."""
    pts = []
    for t in np.linspace(math.radians(90), math.radians(270), 9): pts.append((a[0] + math.cos(t) * ra, a[1] + math.sin(t) * ra, x))
    for t in np.linspace(math.radians(-90), math.radians(90), 7): pts.append((b[0] + math.cos(t) * rb, b[1] + math.sin(t) * rb, x))
    pts.append(pts[0])
    bm = bmesh.new()
    path = [v(p) for p in pts]
    out = []
    for p, q in zip(path, path[1:]):
        n = max(1, round((q - p).length / ((1.6 if D >= 1 else 3.4) * S)))
        out += [(p + (q - p) * i / n, (q - p).normalized()) for i in range(n)]
    for i, (p, d) in enumerate(out):
        s = Vector((1, 0, 0)); u = d.cross(s); wd = (.95 if i % 2 else .6) * S
        L = (.95 if D >= 1 else 1.7) * S; h = .55 * S
        q = [bm.verts.new(p + d * L * j + u * h * k + s * wd * m) for m in (-1, 1) for j, k in ((-1,-1),(1,-1),(1,1),(-1,1))]
        for f in ((0,1,2,3), (4,5,6,7), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7)): bm.faces.new([q[k] for k in f])
    _obj(bm, zone, smooth=False)

def sprocket(c, r, x, zone="metal"):
    n = max(10, int(r * (3 if D >= 1 else 1.8)))
    out = []
    for i in range(n * 2):
        t = i / (n * 2) * 2 * math.pi; q = r if i % 2 else r - .9
        out.append((c[0] + math.sin(t) * q, c[1] + math.cos(t) * q))
    holes = [circle(c[0] + math.sin(t) * r * .62, c[1] + math.cos(t) * r * .62, r * .2, 10) for t in np.linspace(0, 2*math.pi, 6, endpoint=False)] if r > 6 and D >= 1 else []
    plate(out, x, .5, zone, bevel=0, holes=holes)

def spring(a, b, r, turns=8, wire=.55, zone="accent"):
    A, B = np.array(a, float), np.array(b, float)
    d = (B - A) / np.linalg.norm(B - A); s = np.array((0, 0, 1.0)); u = np.cross(d, s); u /= np.linalg.norm(u); s = np.cross(u, d)
    k = 10 if D >= 1 else 6; n = turns * k
    tube([A + (B - A) * i / n + (u * math.cos(i / k * 2*math.pi) + s * math.sin(i / k * 2*math.pi)) * r for i in range(n + 1)], wire, zone, steps=1, sides=6 if D >= 1 else 4, smooth=False)

# ---- Graphics that follow a curved panel ---------------------------------------------------------
def _cat(p, t):
    """Catmull-Rom through the points p at t from 0 to 1."""
    p = np.array(p, float); n = len(p) - 1; x = min(max(t, 0), 1) * n; i = min(int(x), n - 1); x -= i
    a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, n)]
    return .5 * (2 * b + (c - a) * x + (2 * a - 5 * b + 4 * c - d) * x ** 2 + (3 * b - a - 3 * c + d) * x ** 3)
def surface(rows, side=1, lift=.45):
    """Point on a panel: u along the rows, v down across them, pushed outwards by `lift`."""
    def at(u, v): f, y, x = _cat([_cat(r, u) for r in rows], v); return (f, y, (x + lift) * side)
    return at
def strip(at, line, zone="decal", thick=.3, nu=4):
    """Ribbon on a surface; line = [(u, v0, v1), ...]."""
    skin([[at(u, a + (b - a) * k) for u, a, b in line] for k in (0, .5, 1)], thick, zone, nu if D >= 1 else 2, 2 if D >= 1 else 1)
SEG = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg"}
def number(at, text, u0, u1, v0, v1, zone="dark", flip=False, w=.27, slant=.05):
    """Race number on a surface. flip: reads the right way on the side where u runs to the left."""
    n = len(text); cell = 1 / n
    for i, ch in enumerate(text):
        def P(a, b):
            q = (i + .1 + a * .8) * cell; q = 1 - q if flip else q
            return at(u0 + (u1 - u0) * q + slant * (.5 - b) * (-1 if flip else 1) * abs(u1 - u0), v0 + (v1 - v0) * b)
        W, H = w, w * .62
        for s in SEG[ch]:
            a0, a1, b0, b1 = {"a": (0, 1, 0, H), "g": (0, 1, .5 - H / 2, .5 + H / 2), "d": (0, 1, 1 - H, 1), "f": (0, W, 0, .5), "b": (1 - W, 1, 0, .5), "e": (0, W, .5, 1), "c": (1 - W, 1, .5, 1)}[s]
            skin([[P(a0, b0), P(a1, b0)], [P(a0, b1), P(a1, b1)]], .4, zone, 1, 1)
def screws(at, spots, r=.65):
    for u, v in spots:
        a, b = np.array(at(u, v)), np.array(at(min(u + .01, 1), v)); s = 1 if a[2] > 0 else -1
        cyl(a - (0, 0, .4 * s), a + (0, 0, .35 * s), r, "metal", sides=10)

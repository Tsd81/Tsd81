"""DETAIL=.5 python export.py key ... : writes src/shared/Meshes/<key>/ for the game.
Each file returns a list of parts { zone, group, variant, center, size, data }. Data is base64:
u16 vertex count, u16 triangle count, positions as u16 x3 inside the bounding box, then u16 x3 indices."""
import sys, os, math, base64, struct, json, bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, kit, fleet, build
from kit import *
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../src/shared/Meshes")
SCALE = 4.1  # studs in a metre
LIMIT = 185000  # letters in one string/script file

def world(ob, dg):
    me = ob.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); M = np.array(ob.matrix_world)
    P = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    n = len(me.loop_triangles); T = np.empty(n * 3, int); me.loop_triangles.foreach_get("vertices", T); T = T.reshape(-1, 3)
    # to Roblox: right, up, back
    return np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1) * SCALE, T

def split(P, T, angle):
    """One vertex per smooth fan, so that sharp edges stay sharp with computed normals."""
    key = np.round(P / 2e-4).astype(int); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
    T = inv[T]; P = P[first]
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    N = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); L = np.linalg.norm(N, axis=1); ok = L > 1e-9; T, N = T[ok], N[ok] / L[ok][:, None]
    corners = {}
    for i, t in enumerate(T):
        for k in range(3): corners.setdefault(t[k], []).append((i, k))
    out = []; idx = np.empty_like(T); c = math.cos(math.radians(angle))
    for vert, list_ in corners.items():
        groups = []
        for i, k in list_:
            hit = [g for g in groups if any(N[i] @ N[j] >= c for j, _ in g)]
            g = [(i, k)] + [q for h in hit for q in h]
            groups = [h for h in groups if h not in hit] + [g]
        for g in groups:
            for i, k in g: idx[i, k] = len(out)
            out.append(P[vert])
    return np.array(out), idx

def pack(P, T):
    lo, hi = P.min(0), P.max(0); size = np.maximum(hi - lo, 1e-3)
    q = np.round((P - lo) / size * 65535).astype("<u2")
    raw = struct.pack("<HH", len(P), len(T)) + q.tobytes() + T.astype("<u2").tobytes()
    return (lo + hi) / 2, size, base64.b64encode(raw).decode()

def parts(pieces, variant):
    dg = bpy.context.evaluated_depsgraph_get(); buckets = {}
    for ob, z, g in pieces:
        P, T = world(ob, dg)
        if len(T): 
            flat = not all(p.use_smooth for p in ob.data.polygons) if len(ob.data.polygons) else False
            buckets.setdefault((g, z), []).append((P, T, 1 if flat else min(ob["angle"], 45)))
    out = []
    for (g, z), list_ in sorted(buckets.items()):
        V, I, n = [], [], 0
        def flush():
            nonlocal V, I, n
            if V: c, s, d = pack(np.concatenate(V), np.concatenate(I)); out.append(dict(zone=z, group=g, variant=variant, center=c, size=s, data=d, tris=sum(map(len, I))))
            V, I, n = [], [], 0
        for P, T, a in list_:
            p, t = split(P, T, a)
            if not len(p): continue
            if n + len(p) > 15000: flush()
            V.append(p); I.append(t + n); n += len(p)
        flush()
    return out

def lua(v): return "{ " + ", ".join(f"{x:.4f}".rstrip("0").rstrip(".") for x in v) + " }"
def pt(f, y, x=0): return (x * S * SCALE, y * S * SCALE, -f * S * SCALE)

def meta(key):
    """Points the rider and the physics need, in studs."""
    m = {}
    o = (fleet.FLEET.get(key) or fleet.OTHER.get(key) or [0, {}])[1]
    if "R" not in o: return m
    R, F = o["R"], o["F"]; tyres = {g: (c, r, w) for c, r, w, rim, k, g in kit.marks["tyres"]}
    rear = tyres.get("rear") or tyres["rearR"]; front = tyres.get("front") or tyres["frontR"]
    m["rear"] = pt(*R); m["front"] = pt(*F); m["rearRadius"] = rear[1] * S * SCALE; m["frontRadius"] = front[1] * S * SCALE
    m["rake"] = o.get("rake", 27); top = o.get("clamp", 93)
    dg = bpy.context.evaluated_depsgraph_get()
    A = {}
    for ob, z, g in kit.pieces: A.setdefault((g, z), []).append(world(ob, dg)[0])
    A = {k: np.concatenate(v_) for k, v_ in A.items()}
    if key in ("trx250", "banshee", "renegade", "raptor"): m["rake"] = 26; m["steer"] = pt(F[0] - 14, 60 + o.get("up", 0)); m["track"] = o.get("trackf", 50) * S * SCALE
    elif key == "g4": m["steer"] = pt(F[0] - 13, 38); m["rake"] = 13
    else:
        from dirt import fork_line
        m["steer"] = pt(fork_line(F, m["rake"], top), top)
    grip = A["fork", "rubber"]; far = grip[grip[:, 0] > grip[:, 0].max() - .3]; m["grip"] = tuple(far.mean(0))
    if ("body", "seat") in A:
        s = A["body", "seat"]; z0, z1 = s[:, 2].min(), s[:, 2].max(); at = z0 + (z1 - z0) * .46
        near = s[abs(s[:, 2] - at) < .35]; m["seat"] = (0, near[:, 1].max(), at); m["seatBack"] = (0, s[abs(s[:, 2] - (z0 + (z1 - z0) * .85)) < .4][:, 1].max(), z0 + (z1 - z0) * .85)
    else: m["seat"] = pt(R[0] + 42, 28.4); m["seatBack"] = m["seat"]
    if kit.marks["pegs"]: m["peg"] = pt(*kit.marks["pegs"][0])
    elif key == "g4": m["peg"] = pt(R[0] + 40, 28.5, 5)
    else: m["peg"] = pt(o.get("pivot", (44, 30))[0] + 4, 27, 13)
    # lean back around the rear axle until something other than the wheel meets the road
    ax = np.array(pt(*R)); r = m["rearRadius"]; best = 90
    B = np.concatenate([a for (g, z), a in A.items() if not g.startswith("rear") and z != "rubber" and a[:, 2].max() > 0]) - ax
    for d in np.arange(35, 90, .5):
        a = math.radians(d); y = B[:, 1] * math.cos(a) - B[:, 2] * math.sin(a)
        if y.min() < -r: best = d; back = B[y.argmin()] + ax; break
    else: back = ax + (0, 0, r)
    m["scrape"] = best; m["scrapeAt"] = tuple(back)
    if ("body", "tail") in A or ("rear", "tail") in A: m["tail"] = tuple(A.get(("body", "tail"), A.get(("rear", "tail"))).mean(0))
    L = A.get(("fork", "light"), A.get(("body", "light")))
    if L is not None: m["lamp"] = (0, L[:, 1].mean(), L[:, 2].min())
    return m

for key in sys.argv[1:]:
    fleet.make(key); kit.D = float(os.environ.get("DETAIL", .5))
    bpy.context.view_layer.update()
    if key.endswith("_still"): kit.pieces[:] = [(ob, z, "body") for ob, z, g in kit.pieces]; kit.marks["tyres"].clear()  # parked: fewer parts
    dg = bpy.context.evaluated_depsgraph_get(); hub = {g: (c, r) for c, r, w, rim, k, g in kit.marks["tyres"]}
    for i, (ob, z, g) in enumerate(kit.pieces):
        # arms, chain and calipers drawn with a wheel must not turn with it
        if g in hub and z not in ("rubber", "rims", "disc"):
            c, r = hub[g]; P = world(ob, dg)[0]; q = pt(*c); far = np.hypot(P[:, 1] - q[1], P[:, 2] - q[2]).max()
            if far > r * S * SCALE or z == "frame" or (z == "dark" and len(g) < 6): kit.pieces[i] = (ob, z, "fork" if g == "front" else "body")
    m = meta(key); base = list(kit.pieces); tyres = list(kit.marks["tyres"]) if key in fleet.FLEET else []
    alt = []
    n0 = len(kit.pieces)
    for c, r, w, rim, kind, g in tyres:
        group(g); street = kind != "street"
        tyre(c, r - (.6 if street else -.6), w * (1.12 if street and kind == "knob" else 1), rim, "street" if street else "knob", 48)
    bpy.context.view_layer.update(); alt = kit.pieces[n0:]
    out = parts([p for p in base if not (p[1] == "rubber" and tyres and p[2][:4] in ("rear", "fron"))], "") + (parts([p for p in base if p[1] == "rubber" and p[2][:4] in ("rear", "fron")], "stock") + parts(alt, "other") if tyres else [])
    if tyres: m["stockTire"] = "street" if tyres[0][4] == "street" else "knob"
    folder = os.path.join(ROOT, key); os.makedirs(folder, exist_ok=True)
    for f in os.listdir(folder): os.remove(os.path.join(folder, f))
    files, size = [[]], 0
    for p in out:
        assert len(p["data"]) < LIMIT, (key, p["zone"], len(p["data"]))
        if size + len(p["data"]) > LIMIT: files.append([]); size = 0
        files[-1].append(p); size += len(p["data"]) + 200
    for i, f in enumerate(files):
        with open(f"{folder}/P{i + 1}.luau", "w") as h:
            h.write("-- Made by tools/models/export.py\nreturn {\n")
            for p in f: h.write(f'\t{{ zone = "{p["zone"]}", group = "{p["group"]}", variant = "{p["variant"]}", center = {lua(p["center"])}, size = {lua(p["size"])}, data = "{p["data"]}" }},\n')
            h.write("}\n")
    with open(f"{folder}/init.luau", "w") as h:
        h.write("-- Made by tools/models/export.py: measures in studs\nreturn {\n")
        for k, q in m.items(): h.write(f"\t{k} = " + (f'"{q}"' if isinstance(q, str) else lua(q) if isinstance(q, tuple) else f"{q:.4f}") + ",\n")
        h.write("}\n")
    main = sum(p["tris"] for p in out if p["variant"] != "other")
    print(key, "tris", main, "parts", len(out), "KB", sum(len(p["data"]) for p in out) // 1024, "scrape", m.get("scrape"), flush=True)

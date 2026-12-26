"""Draws the city from the list made by tests/dump_city.luau. python city.py city.json name:x,y,z:tx,ty,tz:lens ..."""
import bpy, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
D = json.load(open(sys.argv[1])); OUT = os.environ.get("OUT", "/tmp")
bpy.ops.wm.read_factory_settings(use_empty=True)
S = 0.1
def lin(c): return tuple(((x/255)/12.92 if x/255 <= .04045 else ((x/255+.055)/1.055)**2.4) for x in c) + (1,)
def unit(kind):
    if kind == "Block": return [(x,y,z) for x in (-.5,.5) for y in (-.5,.5) for z in (-.5,.5)], [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    if kind == "Wedge": return [(-.5,-.5,-.5),(.5,-.5,-.5),(-.5,-.5,.5),(.5,-.5,.5),(-.5,.5,.5),(.5,.5,.5)], [(0,1,3,2),(2,3,5,4),(0,4,5,1),(0,2,4),(1,5,3)]
    if kind == "Cylinder":
        n = 20; v = [(x, math.cos(t)*.5, math.sin(t)*.5) for x in (-.5,.5) for t in [k/n*2*math.pi for k in range(n)]]
        return v, [tuple(range(n)), tuple(range(2*n-1, n-1, -1))] + [(k, n+k, n+(k+1)%n, (k+1)%n) for k in range(n)]
    n, m = 14, 9; v = [(0,.5,0)] + [(math.sin(b)*math.cos(a)*.5, math.cos(b)*.5, math.sin(b)*math.sin(a)*.5) for b in [k/m*math.pi for k in range(1,m)] for a in [k/n*2*math.pi for k in range(n)]] + [(0,-.5,0)]
    f = [(0,1+(k+1)%n,1+k) for k in range(n)]
    for r in range(m-2): f += [(1+r*n+k,1+r*n+(k+1)%n,1+(r+1)*n+(k+1)%n,1+(r+1)*n+k) for k in range(n)]
    e = len(v)-1; return v, f + [(e,1+(m-2)*n+k,1+(m-2)*n+(k+1)%n) for k in range(n)]
U = {k: unit(k) for k in ("Block","Wedge","Cylinder","Ball")}
mats = {}
def mat(c, k, glass=0):
    c = [min(255, x) for x in c]; key = (tuple(int(x)//4 for x in c), k, bool(glass))
    if key in mats: return mats[key]
    m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = lin(c); b.inputs["Roughness"].default_value = {"Glass": .08, "Metal": .4, "Marble": .25, "Asphalt": .85, "Neon": .3}.get(k, .8)
    if k == "Metal": b.inputs["Metallic"].default_value = .4
    if k == "Glass": b.inputs["Metallic"].default_value = .55
    if glass: b.inputs["Alpha"].default_value = .25
    if k == "Neon": b.inputs["Emission Color"].default_value = lin(c); b.inputs["Emission Strength"].default_value = float(os.environ.get("GLOW", 2))
    if k in ("Asphalt","Concrete","Brick","Grass","Ground","Sand"):
        t = nt.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = .8 if k in ("Asphalt","Grass","Ground","Sand") else 1.5; t.inputs["Detail"].default_value = 8
        g = nt.nodes.new("ShaderNodeNewGeometry"); nt.links.new(g.outputs["Position"], t.inputs["Vector"])
        r = nt.nodes.new("ShaderNodeHueSaturation"); r.inputs["Color"].default_value = lin(c); q = nt.nodes.new("ShaderNodeMapRange"); q.inputs[1].default_value=.3; q.inputs[2].default_value=.7; q.inputs[3].default_value=.72; q.inputs[4].default_value=1.2
        nt.links.new(t.outputs[0], q.inputs[0]); nt.links.new(q.outputs[0], r.inputs["Value"]); nt.links.new(r.outputs[0], b.inputs["Base Color"])
    mats[key] = m; return m
batches = {}
def push(kind, M, size, m):
    v, f = U[kind]; B = batches.setdefault(m.name, ([], [], m)); o = len(B[0])
    for p in v:
        q = M @ Vector((p[0]*size[0], p[1]*size[1], p[2]*size[2])); B[0].append((q.x*S, -q.z*S, q.y*S))
    B[1].extend([tuple(o+i for i in g) for g in f])
CARS = [(170,174,180),(24,25,28),(150,26,30),(34,62,120),(226,228,230),(82,88,92),(190,150,60)]
def car(M, kind, p):
    c = (24,26,30) if kind == "police" else CARS[int(p*977) % len(CARS)]
    def b(x,y,z,sx,sy,sz,col,k="Metal"): push("Block", M @ Matrix.Translation((x,y,z)), (sx,sy,sz), mat(col,k))
    b(0,2.1,0,6.4,2.2,15.6,c); b(0,3.9,.8,5.4,1.7,7.6,(30,40,50),"Glass"); b(0,4.8,.9,5.2,.3,6.2,(236,236,238) if kind == "police" else c)
    if kind == "police": b(0,2.2,.5,6.5,1.7,6,(236,236,238)); b(-1.2,5.2,.8,2,.5,1,(255,40,40),"Neon"); b(1.2,5.2,.8,2,.5,1,(40,90,255),"Neon")
    for s in (-1,1):
        b(s*2.3,2.4,-7.85,1.3,.6,.1,(255,250,235),"Neon"); b(s*2.3,2.5,7.85,1.3,.6,.1,(200,20,20),"Neon")
        for z in (-4.8,4.8): push("Cylinder", M @ Matrix.Translation((s*2.8,1.25,z)), (.9,2.5,2.5), mat((20,20,22),"Rubber"))
texts = []
for p in D["pieces"]:
    m = p["m"]; M = Matrix(((m[3],m[4],m[5],m[0]),(m[6],m[7],m[8],m[1]),(m[9],m[10],m[11],m[2]),(0,0,0,1)))
    if p.get("car"): car(M, p["car"], p.get("p") or 0); continue
    if not p.get("d"):  # a tree: trunk and crown, enough for a picture of the map
        push("Cylinder", M @ Matrix.Translation((0,6,0)) @ Matrix.Rotation(math.pi/2,4,"Z"), (12,1.2,1.2), mat((96,74,54),"Wood")); push("Ball", M @ Matrix.Translation((0,14,0)), (13,11,13), mat((70,112,46),"Leaf")); continue
    push(p["s"], M, p["d"], mat(p["c"], p["k"], p.get("g")))
    if p.get("t"): texts.append((m[:3], p))
if os.environ.get("TRAFFIC"):
    for x,y,z,a in json.loads(os.environ["TRAFFIC"]): car(Matrix.Translation((x,y,z)) @ Matrix.Rotation(a,4,"Y"), "c", abs(x*z) % 1)
for v, f, m in batches.values():
    me = bpy.data.meshes.new("b"); me.from_pydata(v, [], f); me.materials.append(m); o = bpy.data.objects.new("b", me); bpy.context.scene.collection.objects.link(o)
for (x,y,z), p in texts:
    t = bpy.data.curves.new("t", "FONT"); t.body = p["t"]; t.size = p["d"][1]*S*.8; t.align_x = "CENTER"; t.align_y = "CENTER"; t.font = bpy.data.fonts.load("/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf")
    o = bpy.data.objects.new("t", t); t.materials.append(mat(p["tc"], "Neon")); left = p.get("face") == "Left"
    o.location = ((x-1.2)*S, -z*S, y*S) if left else (x*S, -(z+.6)*S, y*S); o.rotation_euler = (math.pi/2, 0, -math.pi/2 if left else 0); bpy.context.scene.collection.objects.link(o)
P = D["park"]; G = D["ground"]; n = len(G); v = []; f = []
for i in range(n):
    for j in range(n):
        v.append(((P["x0"]+(P["x1"]-P["x0"])*i/(n-1))*S, -(P["z0"]+(P["z1"]-P["z0"])*j/(n-1))*S, G[i][j]*S))
for i in range(n-1):
    for j in range(n-1): f.append((i*n+j, i*n+j+1, (i+1)*n+j+1, (i+1)*n+j))
me = bpy.data.meshes.new("g"); me.from_pydata(v, [], f); me.materials.append(mat((112,126,62),"Grass")); me.materials.append(mat((140,104,70),"Ground")); me.materials.append(mat((222,200,150),"Sand"))
for q in me.polygons: q.use_smooth = True; q.material_index = 1 if abs(q.center.y) < 4.2 else 2 if q.center.z < .06 else 0
bpy.context.scene.collection.objects.link(bpy.data.objects.new("g", me))
bpy.ops.mesh.primitive_plane_add(size=3000, location=(0,0,-.25)); w = bpy.context.object; wm = mat((38,92,120),"Water"); bb = next(n for n in wm.node_tree.nodes if n.type=="BSDF_PRINCIPLED"); bb.inputs["Roughness"].default_value=.12
t = wm.node_tree.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = 500; bu = wm.node_tree.nodes.new("ShaderNodeBump"); bu.inputs["Strength"].default_value=.15; wm.node_tree.links.new(t.outputs[0], bu.inputs["Height"]); wm.node_tree.links.new(bu.outputs[0], bb.inputs["Normal"]); w.data.materials.append(wm)
s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = int(os.environ.get("N", 32)); s.cycles.use_denoising = True; q = float(os.environ.get("Q", 1)); s.render.resolution_x, s.render.resolution_y = int(1600*q), int(900*q)
W = bpy.data.worlds.new("w"); s.world = W; W.use_nodes = True; nt = W.node_tree; sky = nt.nodes.new("ShaderNodeTexSky"); sky.sun_elevation = math.radians(float(os.environ.get("SUN", 32))); sky.sun_rotation = math.radians(float(os.environ.get("DIR", 215))); sky.sun_size = math.radians(1.5)
bg = next(n for n in nt.nodes if n.type=="BACKGROUND"); nt.links.new(sky.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = float(os.environ.get("SKY", .12)); s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Medium High Contrast"
for a in sys.argv[2:]:
    name, pos, to, lens = a.split(":"); L = [Vector((float(k[0])*S, -float(k[2])*S, float(k[1])*S)) for k in (pos.split(","), to.split(","))]
    c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); s.collection.objects.link(o); c.clip_end = 5000
    if lens.startswith("o"): c.type = "ORTHO"; c.ortho_scale = float(lens[1:])*S
    else: c.lens = float(lens)
    o.location = L[0]; o.rotation_euler = (L[1]-L[0]).to_track_quat("-Z","Y").to_euler(); s.camera = o
    s.render.filepath = f"{OUT}/{name}.png"; bpy.ops.render.render(write_still=True)

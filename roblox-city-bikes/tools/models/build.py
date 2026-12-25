"""python build.py varg:35 ... renders one or more vehicles from an angle."""
import sys, os, math, bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *
import fleet, colors
OUT = os.environ.get("OUT", "/tmp/claude-0/-home-user/f79221c4-1717-582c-a912-e214f567edd7/scratchpad/shots")
os.makedirs(OUT, exist_ok=True)
LOOK = {  # colour, roughness, metallic
 "body": ((12,12,14), .28, 0), "frame": ((26,27,30), .42, .5), "seat": ((14,14,15), .85, 0), "rims": ((16,16,18), .32, .6), "fork": ((20,20,23), .28, .7),
 "dark": ((20,21,23), .55, .1), "rubber": ((12,12,12), .9, 0), "metal": ((170,172,178), .28, 1), "metal2": ((74,77,84), .42, .9), "disc": ((150,152,158), .3, 1),
 "glass": ((16,20,26), .06, .3), "white": ((232,234,238), .35, 0), "blue": ((20,60,235), .2, 0), "red": ((225,20,24), .2, 0), "wood": ((92,72,54), .9, 0), "leaf": ((70,112,46), .8, 0),
 "accent": ((196,150,60), .35, .8), "accent2": ((52,54,60), .4, .8), "light": ((235,240,250), .08, 0), "tail": ((190,10,14), .25, 0), "screen": ((30,60,90), .1, 0), "chrome": ((215,217,222), .12, 1)}
LOOK.update({"side": LOOK["body"], "plate": ((238,240,243), .35, 0), "decal": ((60,63,69), .3, 0), "ink": ((16,16,18), .4, 0), "stitch": ((44,45,50), .8, 0)})
def lin(c): return tuple(((x/255)/12.92 if x/255 <= .04045 else ((x/255+.055)/1.055)**2.4) for x in c) + (1,)
def materials(key=None):
    own = colors.STOCK.get(key, {})
    for z, (c, r, m) in LOOK.items():
        if z in own: c = own[z]; m = 0 if z not in ("accent",) else m; r = .24 if z in ("body", "side", "frame", "decal", "fork", "rims") else r
        k = bpy.data.materials.new(z); k.use_nodes = True
        b = next(n for n in k.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = lin(c); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
        if z == "light": b.inputs["Emission Color"].default_value = (1,1,1,1); b.inputs["Emission Strength"].default_value = .6
    for ob, z, g in kit.pieces:
        ob.data.materials.clear(); ob.data.materials.append(bpy.data.materials[z])
def finish():
    """Smooth by angle, count triangles."""
    for ob, z, g in kit.pieces:
        ob.data.set_sharp_from_angle(angle=math.radians(ob["angle"])) if all(p.use_smooth for p in ob.data.polygons) else None
def triangles():
    dg = bpy.context.evaluated_depsgraph_get(); n = {}
    for ob, z, g in kit.pieces:
        me = ob.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); n[g, z] = n.get((g, z), 0) + len(me.loop_triangles)
    return n
def scene(res=(1500, 1000), samples=48):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = samples; s.cycles.use_denoising = True; s.cycles.device = "CPU"
    s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = "Standard"; s.view_settings.exposure = -.45
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.86,.88,.92,1); bg.inputs[1].default_value = .9
    bpy.ops.mesh.primitive_plane_add(size=400); f = bpy.context.object
    m = bpy.data.materials.new("floor"); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value = (.6,.6,.61,1); b.inputs["Roughness"].default_value = .6; f.data.materials.append(m)
    for loc, size, e in (((3,2,3.2), 2.5, 190), ((-3,-1.5,2.6), 3, 120), ((0,-3,3), 2, 90), ((2.5,-2,1.0), 1.5, 50)):
        l = bpy.data.lights.new("a", "AREA"); l.energy = e; l.size = size; o = bpy.data.objects.new("a", l); o.location = loc
        o.rotation_euler = (Vector((0,.7,.5)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); s.collection.objects.link(o)
def camera(angle, dist=3.3, height=1.15, look=(0,.72,.56), lens=50):
    c = bpy.data.cameras.new("c"); c.lens = lens; o = bpy.data.objects.new("c", c); bpy.context.scene.collection.objects.link(o)
    a = math.radians(angle); L = Vector(look)  # 90 = pure right side, 0 = front
    o.location = L + Vector((math.sin(a) * dist, math.cos(a) * dist, height - look[2])); o.rotation_euler = (L - o.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = o
if __name__ == "__main__":
    for arg in sys.argv[1:]:
        key, *an = arg.split(":")
        fleet.make(key); finish(); materials(key)
        t = triangles(); print(key, sum(t.values()), {"/".join(k): n for k, n in t.items() if n > 2500})
        q = float(os.environ.get("Q", 1)); scene((int(1500 * q), int(1000 * q)), int(os.environ.get("N", 32)))
        ln = [ob for ob, z, g in kit.pieces]
        for a in an or ["90"]:
            p = [float(x) for x in a.split("/")]
            if key in fleet.OTHER and len(p) == 1: p += {"heli": [16, 4, (0,-.9,1.5)], "policebike": [3.4, 1.2, (0,.7,.6)]}.get(key, [.9, .2, (0,0,.02)] if key[:2] == "h_" or key == "goggles" else [9, 2.2, (0,0,2.6 if "tree" in key else .7)] if "tree" not in key else [14, 3, (0,0,2.6)])
            camera(*p); bpy.context.scene.render.filepath = f"{OUT}/{key}_{int(p[0])}.png"; bpy.ops.render.render(write_still=True)

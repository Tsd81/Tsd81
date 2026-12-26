"""One actor for the pictures, saved as a .blend. python actor.py out.blend key [pose.json index helmet pitch lean]"""
import sys,json,math,os
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),"../models"))
import bpy,build,fleet,kit,people,colors
from mathutils import Matrix,Vector
out,key=sys.argv[1:3]; K=1/4.1
B=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
def conv(p): return Vector((p[0]*K,-p[2]*K,p[1]*K))
def frame(m):
    M=(B@Matrix((m[3:6],m[6:9],m[9:12]))@B.transposed()).to_4x4(); M.translation=conv(m[:3]); return M
for z,c in json.loads(os.environ.get("PAINT","{}")).items(): colors.STOCK[key][z]=tuple(c)      # PAINT='{"body":[r,g,b]}' paints zones
fleet.make(key); n=len(kit.pieces)
if key=="policebike": people.officer({})
build.finish(); build.materials(key); bpy.context.view_layer.update()
if key=="policebike":
    own=colors.STOCK["officer"]; d=json.load(open(sys.argv[3]))[0]
    for ob,z,g in kit.pieces[n:]:
        q=bpy.data.materials[z].copy(); ob.data.materials[0]=q
        if z in own: next(x for x in q.node_tree.nodes if x.type=="BSDF_PRINCIPLED").inputs["Base Color"].default_value=build.lin(own[z])
        ob.matrix_world=frame(d[g])@ob.matrix_world
objs=[p[0] for p in kit.pieces]
if len(sys.argv)>4:
    d=json.load(open(sys.argv[3]))[int(sys.argv[4])]; helmet=sys.argv[5]; pitch,lean=float(sys.argv[6]),float(sys.argv[7])
    SKIN,TOP,SLEEVE,LEG,SHOE=(.78,.52,.34,1),(.012,.012,.016,1),(.55,.03,.03,1),(.03,.05,.12,1),(.7,.7,.7,1)
    for l in d["limbs"]:
        s,nm=l["s"],l["n"]; M=frame(l["m"])
        if nm=="Head":
            M=M@Matrix.Translation((0,0,.05))@Matrix.Rotation(math.radians(float(os.environ.get("NOD",0))),4,"X")@Matrix.Rotation(math.radians(float(os.environ.get("LOOK",0))),4,"Z"); head=M@Matrix.Scale(1.18,4)
        bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object
        w=.74 if 'Arm' in nm or 'Hand' in nm else .86 if 'Leg' in nm or 'Foot' in nm else .95; o.scale=(s[0]*K*w,s[2]*K*(1 if 'Foot' in nm else w),s[1]*K*(1.12 if 'Hand' not in nm else 1.6)); bpy.ops.object.transform_apply(scale=True); o.matrix_world=M
        b=o.modifiers.new("b","BEVEL"); b.width=.055 if "Arm" in nm or "Leg" in nm else .045; b.segments=6
        for p in o.data.polygons: p.use_smooth=True
        c=SKIN if nm=="Head" else TOP if "Hand" in nm or "Torso" in nm else SLEEVE if "Arm" in nm else SHOE if "Foot" in nm else LEG
        mt=bpy.data.materials.new("x"); mt.use_nodes=True; q=next(x for x in mt.node_tree.nodes if x.type=="BSDF_PRINCIPLED"); q.inputs["Base Color"].default_value=c; q.inputs["Roughness"].default_value=.55
        o.data.materials.append(mt); objs.append(o)
    # helmet at the head
    k=len(kit.pieces); fn,a=fleet.OTHER[helmet]; fn(dict(a)); own=colors.STOCK.get(helmet,{})
    for ob,z,g in kit.pieces[k:]:
        ob.data.set_sharp_from_angle(angle=math.radians(ob["angle"]))
        col=own.get(z) or build.LOOK.get(z,((40,40,42),.4,0))[0]; mt=bpy.data.materials.new("h"); mt.use_nodes=True
        q=next(x for x in mt.node_tree.nodes if x.type=="BSDF_PRINCIPLED"); q.inputs["Base Color"].default_value=build.lin(col); q.inputs["Roughness"].default_value=.22
        ob.data.materials.clear(); ob.data.materials.append(mt); ob.matrix_world=head@ob.matrix_world; objs.append(ob)
    bpy.context.view_layer.update()
    ax=conv(d["rear"]); g=Vector((0,ax.y,0))
    T=Matrix.Translation(g)@Matrix.Rotation(math.radians(lean),4,"Y")@Matrix.Translation(-g)@Matrix.Translation(ax)@Matrix.Rotation(math.radians(pitch),4,"X")@Matrix.Translation(-ax)
    for o in objs: o.matrix_world=T@o.matrix_world
c=bpy.data.collections.new("actor")
for o in objs:
    for u in list(o.users_collection): u.objects.unlink(o)
    c.objects.link(o)
bpy.context.scene.collection.children.link(c)
bpy.ops.wm.save_as_mainfile(filepath=out)

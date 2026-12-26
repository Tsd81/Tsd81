"""Renders a picture: the city from city.py with actors in it. python shot.py city.json actors_dir shot.json out.png"""
import sys,json,math,os
src,actors,shot,out=sys.argv[1:5]; H=json.load(open(shot)); D=json.load(open(src))
cx,cz=H["at"]; near=H.get("near",170); parked=[]; keep=[]
for p in D["pieces"]:
    m=p["m"]
    if p.get("car"):
        if abs(m[2]-cz)<near and abs(m[0]-cx)<60: parked.append(m); continue
    elif not p.get("d"): keep.append(p); continue
    elif max(p["d"])<300 and (abs(m[0]-cx)>H.get("wide",420) or abs(m[2]-cz)>900): continue
    if p["s"] in ("Ball","Cylinder") and p["d"][1]>1.2 and any(abs(m[0]-x)<9 and abs(m[2]-z)<9 for x,z in H.get("clear",[])): continue
    keep.append(p)
D["pieces"]=keep; tmp=out+".json"; json.dump(D,open(tmp,"w")); sys.argv=["city.py",tmp]
here=os.path.dirname(os.path.abspath(__file__)); exec(open(os.path.join(here,"../models/city.py")).read()); os.remove(tmp)
F=.1/.2439; lib={}
def place(key,x,y,z,turn=0,scale=1):
    if key not in lib:
        with bpy.data.libraries.load(f"{actors}/{key}.blend") as (a,b): b.collections=["actor"]
        lib[key]=b.collections[0]
    e=bpy.data.objects.new(key,None); e.instance_type="COLLECTION"; e.instance_collection=lib[key]; e.scale=(F*scale,)*3
    e.location=(x*S,-z*S,y*S); e.rotation_euler=(0,0,math.radians(turn)); bpy.context.scene.collection.objects.link(e); return e
kinds=("sedan","suv","hatch")
for i,m in enumerate(parked):
    fx,fz=-m[5],-m[11]   # look vector
    place(kinds[i*7%3],m[0],m[1],m[2],math.degrees(math.atan2(-fx,-fz)))
for a in H["actors"]: place(*a)
def light(kind,x,y,z,e,c,size=.3,to=None):
    l=bpy.data.lights.new("l",kind); l.energy=e; l.color=c; o=bpy.data.objects.new("l",l); o.location=(x*S,-z*S,y*S)
    if kind=="AREA": l.size=size
    else: l.shadow_soft_size=size
    if to: o.rotation_euler=(Vector((to[0]*S,-to[2]*S,to[1]*S))-o.location).to_track_quat("-Z","Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
for l in H.get("lights",[]): light(*l)
s=bpy.context.scene; q=float(os.environ.get("Q",1)); s.render.resolution_x,s.render.resolution_y=int(H["size"][0]*q),int(H["size"][1]*q)
c=bpy.data.cameras.new("c"); o=bpy.data.objects.new("c",c); s.collection.objects.link(o); s.camera=o; c.lens=H["lens"]; c.clip_end=5000; c.clip_start=.01
L=[Vector((k[0]*S,-k[2]*S,k[1]*S)) for k in (H["from"],H["to"])]; o.location=L[0]
o.rotation_euler=(L[1]-L[0]).to_track_quat("-Z","Y").to_euler(); o.rotation_euler.rotate_axis("Z",math.radians(H.get("roll",0)))
if H.get("focus"): c.dof.use_dof=True; c.dof.focus_distance=H["focus"]*S; c.dof.aperture_fstop=H.get("f",.05)
s.view_settings.exposure=H.get("exposure",0)
s.render.filepath=out; bpy.ops.render.render(write_still=True)

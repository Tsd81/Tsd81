"""Which builder and which measures each vehicle uses."""
import kit, dirt, road, quad, traffic, gear
MX = dict(R=(0, 34), F=(148, 35), pivot=(58, 41))
LT = dict(R=(0, 32), F=(127, 32.5), pivot=(48, 38), rake=25, clamp=84, clampgap=15, legs=8.6, tube=2.4, nose="lamp", bars=37, rise=9, fdisc=11, rdisc=10, armw=8, armh=3, rs=9.5, guards=False, fenderlen=.86, pad=False)
MN = dict(R=(0, 26), F=(116, 26), pivot=(44, 30), rake=25, clamp=76, clampgap=13, legs=7.6, tube=2.1, nose="round", bars=34, rise=12, fdisc=9, guards=False, fenderlen=.62, pad=False)
FLEET = {
  "spark": (dirt.mini, dict(MN)),
  "gt54": (dirt.mini, dict(MN, mag=True, up=2, F=(120, 26), rise=8)),
  "g4": (dirt.scooter, dict(R=(0, 14), F=(108, 14))),
  "falcon": (dirt.light, dict(LT, wings=True, packfins=False)),
  "lightbee": (dirt.light, dict(LT)),
  "xxx": (dirt.light, dict(LT, F=(122, 31), fr=31, frim=23.4, rr=30.5, rrim=22.6, R=(0, 30.5), nose="plate", up=-1)),
  "eride": (dirt.light, dict(LT, wings=True, F=(130, 34), fr=34, frim=26, armw=8.4)),
  "ultrabee": (dirt.light, dict(LT, wings=True, F=(138, 34.5), fr=34.5, frim=26.4, R=(0, 33), rr=33, rw=10.5, pivot=(54, 40), clamp=90, up=7, legs=9.6, tube=2.7, motorr=9.6, guards=True, cover=8.4)),
  "komodo": (dirt.electric_big, dict(MX, F=(143, 35), nose="lamp", platehang=True, tail=.9)),
  "stormbee": (dirt.electric_big, dict(MX, F=(146, 35), nose="lamp", platehang=True)),
  "varg": (dirt.varg, dict(MX)),
  "yz250": (dirt.petrol, dict(MX)),
  "sxf450": (dirt.petrol, dict(MX, F=(149, 35), exhaust="metal2")),
  "smc690": (dirt.petrol, dict(MX, F=(147, 30.5), R=(0, 31.5), sumo=True, cast=True, nose="lamp", platehang=True, fenderlen=.7, fdisc=16, exhaust="metal2")),
  "grom": (road.grom, dict(R=(0, 26.5), F=(120, 26.5), pivot=(42, 33), rake=25, clamp=78, clampgap=13, legs=8, tube=2.5, nose="none", bars=34, rise=11, guards=False, fender=False, pad=False, fr=26, rr=26.5, fw=12, rw=13, frim=15.8, rrim=15.8, fdisc=11, rdisc=9.5, arms=5, armw=8.4, armh=3, rs=8, armzone="frame")),
  "mt07": (road.naked, dict(R=(0, 32), F=(140, 30), pivot=(52, 40), rake=24.5, clamp=88, clampgap=16, legs=10.5, tube=2.6, nose="none", bars=36, rise=9, guards=False, fender=False, pad=False, fr=30, rr=31.8, fw=12.2, rw=18, frim=21.8, rrim=21.8, fdisc=15, rdisc=12, twin=True, armw=12, armh=4.4, rs=9, arms=5)),
  "r1": (road.sport, dict(R=(0, 32.5), F=(140.5, 30), pivot=(54, 42), rake=24, clamp=82, clampgap=15, legs=11, tube=2.8, nose="none", bars=32, rise=-3, guards=False, fender=False, pad=False, fr=30, rr=32.4, fw=12.2, rw=20, frim=21.8, rrim=21.8, fdisc=16, rdisc=11, twin=True, armw=13, armh=5.4, rs=9, arms=5)),
  "trx250": (quad.quad, dict(R=(0, 25), F=(113, 26), up=0, fins=True, track=42, trackf=45)),
  "banshee": (quad.quad, dict(R=(0, 25), F=(128, 27), up=1, exhaust="chrome", bumper="chrome", lamps=12)),
  "renegade": (quad.quad, dict(R=(0, 31), F=(130, 32), up=10, sharp=3, track=50, trackf=52, lamps=17)),
  "raptor": (quad.quad, dict(R=(0, 27), F=(128, 28), up=4, sharp=2, lamps=9)),
}
OTHER = {
  "sedan": (traffic.car, traffic.SEDAN), "suv": (traffic.car, traffic.SUV), "hatch": (traffic.car, traffic.HATCH),
  "police": (traffic.car, dict(traffic.SEDAN, police=True)), "heli": (traffic.heli, {}),
  "h_open": (gear.open_, {}), "h_full": (gear.full, {}), "h_cross": (gear.cross, {}), "h_mohawk": (gear.mohawk, {}), "h_crown": (gear.crown, {}), "goggles": (gear.goggles, {}),
  "policebike": (road.police, dict()),
  "palm": (traffic.palm, {}),
  "tree1": (traffic.tree, dict(seed=1, high=560)), "tree2": (traffic.tree, dict(seed=5, high=460)),
}
OTHER["policebike"] = (road.police, dict(FLEET["mt07"][1]))
def make(key):
    key = key.replace("_still", "")
    kit.reset(); fn, o = (FLEET.get(key) or OTHER[key]); fn(dict(o))

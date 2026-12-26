"""Which builder and which measures each vehicle uses."""
import kit, dirt, road, atv, real, petrol, traffic, gear, people
MX = dict(R=(0, 34), F=(148, 35), pivot=(58, 41))
E = real.E_FORK
M = dict(E, R=(0, 33), rr=33.4, fr=34.6, rw=11.4, fw=8.6, rrim=22.4, frim=26.4, rake=26.6, clamp=112, clampgap=17, legs=10.4, tube=2.9, bars=40, rise=2, reach=30, guards=True, fdisc=13, rdisc=12, slider="metal2")
FLEET = {
  "spark": (real.spark, dict(E, R=(0, 22.6), F=(102, 24.4), rr=22.6, fr=24.4, rw=8.4, fw=7, rrim=15.6, frim=18, rake=25, clamp=86, clampgap=12, legs=7.4, tube=2, bars=35, rise=5, reach=17, nose="plate", number="01", pad=True, crossbar=True, fdisc=8.6, rdisc=8.4, slider="dark", spokes=28)),
  "gt54": (real.gt54, dict(E, R=(0, 23.2), F=(107, 23.6), rr=23.2, fr=23.6, rw=8.4, fw=7, rrim=15.4, frim=17.8, rake=22.4, clamp=82, clampgap=16, legs=7.4, tube=2.3, bars=34, rise=9, reach=26, fdisc=8.6, rdisc=7.6, rdx=-5.6, spokes=28)),
  "falcon": (real.falcon, dict(E, R=(0, 32), F=(130, 33), rr=32, fr=33, rw=8.6, fw=8, rrim=23.8, frim=24.8, rake=27.2, clamp=101, rise=3, reach=28, slider="accent2", rdisc=9.6)),
  "lightbee": (real.lightbee, dict(E, R=(0, 30.6), F=(125.5, 30.6), rr=30.6, fr=30.6, rw=8.2, fw=7.6, rrim=22.6, frim=22.8, rake=27.4, clamp=94, rise=5, reach=23, slider="dark")),
  "xxx": (real.xxx, dict(E, R=(0, 28.4), F=(121.6, 29), rr=28.4, fr=29, rw=8.2, fw=7.8, rrim=20.6, frim=22, rake=27.2, clamp=93, clampgap=14, rise=6, reach=24, slider="accent2", fdisc=11)),
  "eride": (real.eride, dict(E, R=(0, 31), F=(126, 31.4), rr=31, fr=31.4, rw=9, fw=8.2, rrim=22.6, frim=23.8, rake=22.4, clamp=100, rise=5, reach=24, slider="accent2", fdisc=12)),
  "ultrabee": (real.ultrabee, dict(E, R=(0, 32), F=(138, 32), rr=32, fr=32, rw=10, fw=8.6, rrim=23.4, frim=24.6, rake=28.6, clamp=106, clampgap=18, legs=10, tube=2.9, bars=39, rise=2, reach=27, nose="lamp", nosezone="plate", fdisc=12.4, rdisc=11, slider="dark")),
  "komodo": (real.komodo, dict(E, R=(0, 30.6), F=(133, 31.6), rr=30.6, fr=31.6, rw=10.6, fw=8.4, rrim=20.8, frim=24, rake=28.4, clamp=100, clampgap=17, legs=10, tube=2.9, bars=39, rise=4, reach=29, nose="plate", platezone="body", number="", trim=False, fdisc=11.4, rdisc=11, slider="dark")),
  "stormbee": (real.stormbee, dict(E, R=(0, 33), F=(143, 34), rr=33, fr=34, rw=11, fw=8.6, rrim=23.6, frim=26.4, rake=25.8, clamp=109, clampgap=19, legs=10.4, tube=2.9, bars=40, rise=2, reach=25, nose="lamp", nosezone="plate", guards=True, guardzone="plate", fdisc=13, rdisc=11.6)),
  "varg": (real.varg, dict(E, R=(0, 32.8), F=(147.6, 33.4), rr=33.4, fr=33.8, rw=11.4, fw=8.6, rrim=22.4, frim=26, rake=28.4, clamp=112, clampgap=17, legs=10.4, tube=2.9, bars=40, rise=1, reach=30, nose="plate", number="", trim=False, guards=True, guardzone="dark", fdisc=13, rdisc=11.6, slider="metal2")),
  "yz250": (petrol.yz, dict(M, F=(147.5, 34), nose="plate", number="", barzone="dark", platehigh=1.2, trim=False, platezone="body")),
  "sxf450": (petrol.sxf, dict(M, F=(148.5, 34), nose="plate", number="", trim=False, guardzone="dark")),
  "smc690": (petrol.smc, dict(M, R=(0, 31), F=(150.5, 30), rr=31, fr=30, rw=15.4, fw=12, rrim=21.6, frim=21.6, tyres="street", rake=25, clamp=104, clampgap=18, reach=26, nose="lamp", single=True, nosezone="decal", guards=False, fdisc=16, bars=39, rise=3, rdisc=12)),
  "grom": (petrol.grom, dict(E, R=(0, 25.4), F=(121, 25), rr=25.4, fr=25, fw=12, rw=13, frim=15.6, rrim=15.6, rake=24.6, clamp=84, clampgap=15, legs=8, tube=2.5, reach=24, bars=34, rise=9, fdisc=11, rdisc=9.6, y=False, slider="dark")),
  "mt07": (petrol.naked, dict(E, R=(0, 30.6), F=(139.5, 29.8), rr=30.6, fr=29.8, fw=12.2, rw=18, frim=21.8, rrim=21.8, rake=25.4, clamp=93, clampgap=20, legs=10.5, tube=2.6, reach=24, bars=37, rise=3, fdisc=15, rdisc=12, slider="metal2")),
  "r1": (petrol.sport, dict(E, R=(0, 32), F=(140.5, 30), rr=32, fr=30, fw=12.2, rw=20, frim=21.8, rrim=21.8, rake=24.4, clamp=88, clampgap=17, legs=11, tube=2.8, reach=24, bars=32, rise=-7, fdisc=16, rdisc=11, slider="metal2")),
  "trx250": (atv.classic, dict(R=(0, 24), F=(113, 26), up=-2, track=40, trackf=43, wide=.93, lug="quad")),
  "banshee": (atv.banshee, dict(R=(0, 25.4), F=(128, 26.4), up=0, track=45, trackf=48, alloy="cradle", lug="quad", frim=14.6, rrim=13.4)),
  "renegade": (atv.renegade, dict(R=(0, 32), F=(130, 32), up=16, track=50, trackf=50, fw=20, rw=26, frim=17.4, rrim=17.4, bead=True, shaft=True, hands=True, pod=True)),
  "raptor": (atv.raptor, dict(R=(0, 25), F=(128, 27.4), up=6, track=46, trackf=50, alloy=True, lug="quad", frim=15.4, rrim=13.4, coil="dark")),
}
OTHER = {
  "sedan": (traffic.car, traffic.SEDAN), "suv": (traffic.car, traffic.SUV), "hatch": (traffic.car, traffic.HATCH),
  "police": (traffic.car, dict(traffic.SEDAN, police=True)), "heli": (traffic.heli, {}),
  "h_open": (gear.open_, {}), "h_full": (gear.full, {}), "h_cross": (gear.cross, {}), "h_mohawk": (gear.mohawk, {}), "h_crown": (gear.crown, {}), "goggles": (gear.goggles, {}),
  "policebike": (road.police, dict()),
  "palm": (traffic.palm, {}),
  "tree1": (traffic.tree, dict(seed=1, high=560)), "tree2": (traffic.tree, dict(seed=5, high=460)),
}
OTHER["policebike"] = (petrol.police, dict(FLEET["mt07"][1]))
OTHER["officer"] = (people.officer, {})
def make(key):
    key = key.replace("_still", "")
    kit.reset(); fn, o = (FLEET.get(key) or OTHER[key]); fn(dict(o))

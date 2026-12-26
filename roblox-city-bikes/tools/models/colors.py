"""Factory colours, close to how the real ones are sold (no logos). body = main plastics, side = second plastic,
plate = number field, decal = graphics, ink = numbers. The game reads the same table (export writes Colors.luau)."""
K, W, G = (24,24,27), (238,240,243), (60,63,69)
BLUE, ORANGE, RED = (16,60,190), (255,92,0), (208,18,28)
BASE = dict(frame=(30,31,35), body=K, seat=(26,26,29), rims=(22,22,25), fork=(36,37,42), side=K, plate=W, decal=G, ink=(16,16,18), stitch=(44,45,50), accent=(196,150,60))
def c(**k): return dict(BASE, **k)
STOCK = {
  "spark": c(body=(255,98,20), side=K, decal=K, plate=K, ink=W, frame=(255,98,20), accent=(196,120,50)),
  "gt54": c(body=(70,73,78), side=(34,35,39), decal=(236,88,36), plate=W, frame=(26,27,30), seat=(58,60,64), stitch=(44,45,50), accent=(236,88,36)),
  "falcon": c(body=K, side=(252,182,20), decal=(252,182,20), frame=(34,35,39), accent=(252,182,20), accent2=(188,146,70)),
  "lightbee": c(body=K, side=K, decal=(40,128,200), frame=(214,228,236), fork=(158,104,54), accent2=(150,152,158)),
  "xxx": c(body=(34,35,39), side=K, decal=K, plate=K, ink=W, frame=(26,27,30), accent=(30,90,220), accent2=(196,150,60)),
  "eride": c(body=(30,31,34), side=K, decal=K, frame=(38,39,43), accent=(196,20,28), accent2=(196,150,60)),
  "ultrabee": c(body=(34,35,39), side=(44,46,52), decal=(222,184,98), frame=(140,112,90), fork=(212,158,44), accent=(236,150,30), accent2=(150,152,158)),
  "komodo": c(body=W, side=K, decal=K, plate=W, ink=K, frame=(18,92,56), accent=(176,124,58), accent2=(168,112,58)),
  "stormbee": c(body=(246,226,16), side=(28,30,34), decal=(60,190,226), plate=W, ink=W, frame=(132,136,144), fork=(120,124,132), rims=(150,153,160), accent=W),
  "varg": c(body=(98,99,92), side=W, decal=W, plate=W, frame=(168,170,176), accent=(40,42,47), fork=(188,164,106), accent2=(168,130,76)),
  "yz250": c(body=BLUE, side=K, decal=(90,180,250), plate=W, ink=W, frame=(196,196,188), seat=(18,50,190), stitch=(14,44,140), rims=(18,60,180), accent=(24,90,230), accent2=(128,106,84), fork=(112,92,66)),
  "sxf450": c(body=ORANGE, side=W, decal=(60,160,230), plate=W, frame=(52,54,60), accent=(214,40,30), accent2=(170,150,130), fork=(150,153,158)),
  "smc690": c(body=(88,98,107), side=(30,32,36), decal=(255,104,10), plate=K, ink=W, frame=(255,92,0), rims=(28,28,31), accent=(220,40,30), accent2=(70,73,80)),
  "grom": c(body=(222,22,26), side=K, decal=(26,68,160), plate=W, frame=(30,31,35), rims=(30,31,35), fork=(196,160,40), accent=(240,130,20)),
  "mt07": c(body=(160,161,160), side=(46,47,52), decal=(48,162,236), frame=(36,37,41), rims=(40,150,232), accent=(240,130,20), fork=(34,35,39)),
  "r1": c(body=(16,34,196), side=(34,36,52), decal=(60,180,240), frame=(34,35,40), rims=(20,30,200), fork=(40,41,46), accent=(240,130,20), accent2=(120,100,76)),
  "trx250": c(body=(214,18,26), side=K, decal=W, frame=(30,31,35), rims=(178,182,190)),
  "banshee": c(body=(214,20,28), side=(20,20,23), decal=(250,190,24), plate=(170,174,180), frame=(170,174,180), rims=(168,172,178), accent=(238,176,30)),
  "renegade": c(body=(196,200,202), side=K, decal=K, plate=W, frame=(34,35,39), rims=(28,28,31), accent=(255,186,10), accent2=(240,130,20)),
  "raptor": c(body=(24,42,196), side=W, decal=(80,180,250), plate=W, seat=(24,36,180), stitch=(18,28,140), frame=(166,170,176), rims=(156,160,166), accent=(240,130,20)),
}
STOCK["policebike"] = c(body=W, side=(20,40,110), decal=(20,40,110))
STOCK["officer"] = c(body=(38,62,122), frame=(26,32,54), decal=(20,24,38), side=(24,56,150), plate=W, accent=(214,170,60), wood=(196,150,120), dark=(22,23,27))
if __name__ == "__main__":
    import os
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../src/shared/Colors.luau"), "w") as h:
        h.write("-- Factory colors of every vehicle, close to how the real ones are sold. Made by tools/models/colors.py\nreturn {\n")
        for key, zones in STOCK.items(): h.write(f"\t{key} = {{ " + ", ".join(f"{z} = {{ {q[0]}, {q[1]}, {q[2]} }}" for z, q in zones.items()) + " },\n")
        h.write("}\n")

"""Factory colours, close to how the real ones are sold (no logos). body = main plastics, side = second plastic,
plate = number field, decal = graphics, ink = numbers. The game reads the same table (export writes Colors.luau)."""
K, W, G = (24,24,27), (238,240,243), (60,63,69)
BLUE, ORANGE, RED = (16,60,190), (255,92,0), (208,18,28)
BASE = dict(frame=(30,31,35), body=K, seat=(26,26,29), rims=(22,22,25), fork=(36,37,42), side=K, plate=W, decal=G, ink=(16,16,18), stitch=(44,45,50), accent=(196,150,60))
def c(**k): return dict(BASE, **k)
STOCK = {
  "spark": c(body=(255,88,12), decal=K, side=W, plate=K),
  "gt54": c(body=(92,104,78), decal=K, side=(222,184,120), frame=(26,27,30), seat=(110,72,44), stitch=(84,54,32)),
  "falcon": c(body=(178,184,192), side=(40,42,47), decal=(224,28,36), frame=(120,125,133), accent=(224,28,36)),
  "lightbee": c(body=(20,92,214), side=(26,27,31), decal=W, frame=(34,35,39), fork=(196,150,60)),
  "xxx": c(body=RED, side=K, decal=W, plate=K, ink=W, frame=(34,35,39), accent=RED),
  "eride": c(body=K, side=K, decal=RED, frame=(196,20,28), accent=(196,20,28)),
  "ultrabee": c(body=(232,235,239), side=(44,46,52), decal=(150,214,30), frame=(34,35,39), fork=(196,150,60)),
  "komodo": c(body=(104,110,118), side=K, decal=(255,120,0), plate=K, ink=(255,120,0), frame=(34,35,39), accent=(255,120,0)),
  "stormbee": c(body=W, side=(28,30,34), decal=(20,92,214), plate=(28,30,34), ink=W, frame=(120,125,133)),
  "varg": c(body=RED, side=W, decal=W, plate=W, frame=(70,73,80), accent=RED, fork=(30,31,35)),
  "yz250": c(body=BLUE, side=BLUE, decal=(110,190,255), plate=W, frame=(30,31,36), rims=(18,64,200), accent=(24,90,230)),
  "sxf450": c(body=ORANGE, side=W, decal=(20,22,40), plate=W, frame=(255,92,0), accent=ORANGE, fork=(30,31,35)),
  "smc690": c(body=W, side=ORANGE, decal=ORANGE, plate=K, ink=W, frame=(26,27,30), rims=(28,28,31), accent=ORANGE),
  "grom": c(body=(214,18,26), side=K, decal=W, frame=(30,31,35), rims=(178,132,48), fork=(196,150,60)),
  "mt07": c(body=(150,156,164), side=(34,35,40), decal=(0,190,226), frame=(30,31,35), rims=(0,176,216), accent=(0,190,226), fork=(40,41,46)),
  "r1": c(body=BLUE, side=(20,21,26), decal=(130,200,255), frame=(44,46,52), rims=(18,64,200), fork=(200,152,58)),
  "trx250": c(body=(214,18,26), side=K, decal=W, frame=(30,31,35), rims=(178,182,190)),
  "banshee": c(body=W, side=RED, decal=RED, frame=(200,20,28), seat=(150,16,24), stitch=(110,12,18), rims=(186,190,198)),
  "renegade": c(body=(250,206,0), side=K, decal=K, frame=(34,35,39), rims=(28,28,31), accent=(250,206,0)),
  "raptor": c(body=BLUE, side=K, decal=W, frame=(34,35,39), rims=(24,25,29), accent=(24,90,230)),
}
STOCK["policebike"] = c(body=W, side=(20,40,110), decal=(20,40,110))
STOCK["officer"] = c(body=(38,62,122), frame=(26,32,54), decal=(20,24,38), side=(24,56,150), plate=W, accent=(214,170,60), wood=(196,150,120), dark=(22,23,27))
if __name__ == "__main__":
    import os
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../src/shared/Colors.luau"), "w") as h:
        h.write("-- Factory colors of every vehicle, close to how the real ones are sold. Made by tools/models/colors.py\nreturn {\n")
        for key, zones in STOCK.items(): h.write(f"\t{key} = {{ " + ", ".join(f"{z} = {{ {q[0]}, {q[1]}, {q[2]} }}" for z, q in zones.items()) + " },\n")
        h.write("}\n")

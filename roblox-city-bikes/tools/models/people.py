"""A police officer in boots, gloves and helmet. Every limb is a group with the name of a Roblox limb, so the game can bend it.
Measures are in studs here (1 stud = 24.39 cm); the joints are the same numbers as in src/shared/Officer.luau."""
from kit import *
import kit
K = 24.39
HIP, KNEE, ANKLE, WAIST, SHOULDER, ELBOW, WRIST, NECK = 2.65, 1.45, .35, 3.0, 4.2, 3.4, 2.65, 4.52
HX, SX = .3, .74
def p(f, y, x=0): return (f * K, y * K, x * K)
def limb(points, zone): return tube([p(*q[:3]) for q in points], [q[3] * K for q in points], zone, 5, 14)
def body(rings, zone, sides=22): return loft([(f * K, y * K, w * K, h * K, 90, 2.5, 0) for y, f, w, h in rings], zone, 5, sides)

def officer(o):
    # hips and belt
    group("LowerTorso")
    body([(2.42, 0, .3, .24), (2.62, 0, .5, .34), (2.85, 0, .49, .32), (3.05, 0, .46, .29)], "frame")
    body([(2.9, 0, .52, .345), (2.98, 0, .53, .35), (3.06, 0, .52, .345)], "dark")
    box(.36 * K, 2.98 * K, 0, 2, 3.6, 5, 0, "metal", .4)
    box(-.02 * K, 2.84 * K, .56 * K, 7, 9, 3.4, 8, "dark", .8)          # holster
    for f, x in ((.2, -.47), (-.14, -.52), (-.3, .3), (-.3, -.3)): box(f * K, 2.92 * K, x * K, 4.2, 5, 4.2, 0, "dark", .8)
    # chest, vest, collar
    group("UpperTorso")
    body([(2.98, 0, .45, .28), (3.3, .01, .5, .32), (3.75, .02, .62, .36), (4.1, 0, .66, .33), (4.32, -.01, .5, .27), (4.46, -.01, .24, .2)], "body")
    body([(3.06, .01, .52, .345), (3.4, .02, .55, .375), (3.8, .03, .6, .41), (4.06, .02, .54, .39), (4.16, .01, .42, .34)], "decal")
    for s in (-1, 1):
        box(.38 * K, 3.42 * K, s * .25 * K, 3.4, 7, 9, 0, "dark", .8)
        skin([[p(.36, 4.05, s * .32), p(.1, 4.36, s * .3), p(-.3, 4.1, s * .3)], [p(.36, 4.03, s * .46), p(.1, 4.32, s * .46), p(-.3, 4.06, s * .44)]], 1.2, "decal", 5, 2)
    box(.425 * K, 3.9 * K, -.27 * K, 1.4, 3.6, 3, 0, "accent", .8)       # badge
    box(-.375 * K, 3.78 * K, 0, 1.0, 5.2, 19, 3, "plate", .3)             # white panel on the back
    box(.42 * K, 3.88 * K, .27 * K, 1.0, 2.0, 7.6, 0, "plate", .3)
    cyl(p(.34, 4.0, .44), p(.34, 4.3, .44), 1.5, "dark")                  # radio
    limb([(0, 4.36, 0, .17), (.01, 4.62, 0, .16)], "wood")
    # head in a helmet
    group("Head")
    c = 5.0
    ring = lambda y, f, w, h: (y, f, w, h)
    body([(4.56, .06, .2, .24), (4.68, .05, .33, .38), (4.95, .02, .42, .47), (5.2, 0, .43, .48), (5.42, -.02, .33, .38), (5.55, -.03, .12, .16)], "white", 28)
    skin([[p(.5 * math.cos(a) * 1.02 + .02, y, .45 * math.sin(a) * 1.02) for a in np.linspace(-1.2, 1.2, 9)] for y in (5.26, 5.05, 4.84)], .9, "glass", 3, 4)
    skin([[p(.52 * math.cos(a), 5.34, .47 * math.sin(a)) for a in np.linspace(-3.0, 3.0, 17)], [p(.53 * math.cos(a), 5.27, .475 * math.sin(a)) for a in np.linspace(-3.0, 3.0, 17)]], .8, "side", 2, 1)
    for s, n in ((-1, "Left"), (1, "Right")):
        X = s * SX
        group(n + "UpperArm")
        ball(0, (SHOULDER - .06) * K, (X - s * .03) * K, .23 * K, .23 * K, .23 * K, "body", 16)
        limb([(0, SHOULDER - .02, X - s * .02, .2), (0, SHOULDER - .12, X, .225), (0, 3.8, X + s * .02, .2), (0, ELBOW, X + s * .02, .165)], "body")
        box(0, 3.98 * K, (abs(X) + .2) * s * K, 6, 6.4, 1.2, 0, "accent", .5)
        group(n + "LowerArm")
        limb([(0, ELBOW + .04, X + s * .02, .165), (0, 3.15, X + s * .02, .17), (0, WRIST + .08, X + s * .02, .12)], "body")
        group(n + "Hand")
        body([(WRIST + .1, 0, .13, .13), (WRIST - .02, 0, .115, .14), (WRIST - .2, .02, .1, .17), (WRIST - .36, .04, .085, .13)], "dark", 14)
        for q in pieces[-1:]: q[0].location.x = (X + s * .02) * K * S
        limb([(.1, WRIST - .06, X - s * .03, .055), (.21, WRIST - .2, X - s * .06, .05)], "dark")
        Y = s * HX
        group(n + "UpperLeg")
        limb([(0, HIP + .08, Y * .92, .26), (0, 2.35, Y, .295), (0, 1.85, Y, .24), (0, KNEE, Y, .2)], "frame")
        group(n + "LowerLeg")
        limb([(0, KNEE + .05, Y, .2), (-.02, 1.2, Y, .21), (-.01, .95, Y, .19)], "frame")
        limb([(-.01, 1.02, Y, .215), (-.02, .8, Y, .21), (0, ANKLE - .02, Y, .165)], "dark")
        loft([(.16 * K, 1.5 * K, 4.6, 5.0, 0, 2.6, 0), (.23 * K, 1.42 * K, 3.8, 4.4, 0, 2.6, 0)], "dark", 3, 14)
        kit.pieces[-1][0].location.x = Y * K * S
        group(n + "Foot")
        loft([(-.26 * K, .2 * K, 3.4, 4.6, 0, 2.8, 0), (-.05 * K, .23 * K, 4.2, 5.4, 0, 2.8, 0), (.25 * K, .16 * K, 4.7, 3.7, 0, 2.8, 0), (.5 * K, .12 * K, 3.8, 2.7, 0, 2.8, 0)], "dark", 4, 18)
        kit.pieces[-1][0].location.x = Y * K * S

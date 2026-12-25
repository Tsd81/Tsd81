"""Which builder and which measures each vehicle uses."""
import kit, dirt
MX = dict(R=(0, 34), F=(148, 35), pivot=(58, 41))
FLEET = {
  "varg": (dirt.varg, dict(MX, nose="plate", shroud="blade")),
}
def make(key):
    kit.reset(); fn, o = FLEET[key]; fn(dict(o))

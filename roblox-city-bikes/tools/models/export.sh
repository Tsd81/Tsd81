#!/bin/bash
# Exports every model, four at a time
cd $(dirname $0); export DETAIL=${DETAIL:-.5}
printf "%s\n" ${@:-spark gt54 falcon lightbee xxx eride ultrabee komodo stormbee varg yz250 sxf450 smc690 grom mt07 r1 trx250 banshee renegade raptor sedan suv hatch police heli policebike officer tree1 tree2 palm sedan_still suv_still hatch_still police_still h_open h_full h_cross h_mohawk h_crown goggles} | xargs -P4 -n3 ~/blend/bin/python export.py 2>&1

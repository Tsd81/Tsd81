#!/bin/bash
# sheet.sh name angle key key ... : small pictures of several vehicles side by side
D=$(dirname $0); export OUT=${OUT:-/tmp}; n=$1; a=$2; shift 2
printf "%s\n" "$@" | Q=.5 N=10 xargs -P 2 -I{} ~/blend/bin/python $D/build.py {}:$a 2>&1 | grep -iE "^[a-z0-9_]+ [0-9]+ |error|dirt.py|road.py|atv.py|petrol.py"
python3 - "$OUT" $n $a "$@" <<'P'
import sys; from PIL import Image
o,n,a,*k=sys.argv[1:]; w=Image.new("RGB",(1500,500*((len(k)+1)//2)))
for i,x in enumerate(k): w.paste(Image.open(f"{o}/{x}_{a}.png").convert("RGB").resize((750,500)),(750*(i%2),500*(i//2)))
w.save(f"{o}/{n}.png")
P

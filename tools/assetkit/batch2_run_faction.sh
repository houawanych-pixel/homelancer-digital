#!/bin/bash
# run_faction.sh Camel [despill 1|0] : the Solrath chain for one batch-2 fleet already extracted to work/<lower>/raw
# cut -> build (LOD copies) -> owner lengths -> (green spill out) -> review renders. Originals are never written to.
set -e
F=$1; DS=${2:-1}; L=$(echo $F | tr A-Z a-z); K=/home/claude/assetwork/kit; W=/home/claude/assetwork/work/$L
export GODOT=/home/claude/godot/Godot_v4.3-stable_linux.x86_64 HL_REPO=/home/claude/hl
cd /home/claude/assetwork
[ -f $W/ships/tri_lab.npy ] || python3 -I /home/claude/assetwork/kit2/cut_lineup_banner.py $W > $W/cut.log
cp $W/ships/tri_lab.npy $W/tri_lab.npy
python3 - $L > $W/names.json <<'PY'
import json,sys
L=sys.argv[1]; R=[[1,0,0],[0,0,1],[0,-1,0]]
T=[("capital",110000,2048),("cruiser",56000,1024),("destroyer",56000,1024),("resupply",56000,1024),("trooptransport",56000,1024),("frigate",44000,1024),("escort",40000,1024),("scout",22000,1024),("bomber",40000,1024)]
print(json.dumps({str(i):[L+"_fleet_"+n,t,x,R] for i,(n,t,x) in enumerate(T)}))
PY
python3 -I $K/build.py $W $W/names.json > $W/build.log 2>&1
mkdir -p $W/final $W/clean $W/img
declare -A LEN=([Capital]=1360 [Cruiser]=360 [Destroyer]=260 [Resupply]=220 [TroopTransport]=180 [Frigate]=150 [Escort]=110 [Scout]=45 [Bomber]=30)
for C in Capital Cruiser Destroyer Resupply TroopTransport Frigate Escort Scout Bomber; do
  lc=$(echo $C | tr A-Z a-z)
  python3 -I $K/scale_len.py $W/out/${L}_fleet_${lc}_game.glb $W/final/HL_${F}_${C}.glb ${LEN[$C]} > /dev/null
  if [ "$DS" = 1 ]; then python3 -I $K/despill.py $W/final/HL_${F}_${C}.glb $W/clean/HL_${F}_${C}.glb > /dev/null; else cp $W/final/HL_${F}_${C}.glb $W/clean/; fi
  xvfb-run -a $GODOT --path $HL_REPO --script tools/shipkit/views3.gd -- $W/clean/HL_${F}_${C}.glb $W/img/$C > /dev/null 2>&1 || true
done
python3 - $W $F <<'PY'
import sys,glob
from PIL import Image, ImageDraw
W,F=sys.argv[1],sys.argv[2]; C=["Capital","Cruiser","Destroyer","Resupply","TroopTransport","Frigate","Escort","Scout","Bomber"]
S=300; im=Image.new('RGB',(3*2*S,3*S),(20,22,28)); d=ImageDraw.Draw(im)
for i,c in enumerate(C):
    x,y=(i%3)*2*S,(i//3)*S
    for j,v in enumerate(['top','q']):
        try:
            p=Image.open('%s/img/%s_%s.png'%(W,c,v)).convert('RGB'); w,h=p.size; p=p.crop(((w-h)//2,0,(w+h)//2,h)).resize((S,S)); im.paste(p,(x+j*S,y))
        except Exception as e: pass
    d.text((x+6,y+4),c,fill=(255,220,0))
im.save('%s/review_%s.jpg'%(W,F),quality=85)
PY
grep DECIMATE $W/build.log | sed 's/_fleet_/ /'
ls -la $W/clean | awk '{print $5, $9}'

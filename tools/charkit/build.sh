#!/bin/bash
# build.sh WORK FACTION : rig one sheet, put it in the test project, render the check sheets
set -e
W=$1; F=$2; C=/home/claude/chars; T=$C/gtest; G=/home/claude/godot/Godot_v4.3-stable_linux.x86_64
rm -rf $C/out/$F $T/chars/$F; mkdir -p $C/out/$F $T/chars/$F
python3 $C/tools/rig.py $C/work/$W $F $C/out/$F > $C/out/$F.log
python3 -c "from PIL import Image;Image.open('$C/work/$W/tex.webp').convert('RGB').save('$C/out/$F/${F}_atlas.jpg',quality=88)"
cp $C/out/guard_rifle.jpg $C/out/$F/
cp $C/out/$F/* $T/chars/$F/
cd $T && $G --headless --path . --editor --import --quit 2>&1 | grep -iE "^ERROR|fail" | head -5 || true
for m in walk side; do xvfb-run -a $G --audio-driver Dummy --rendering-driver opengl3 --resolution 1300x1400 --path . --script sheet.gd -- res://chars/$F $C/out/chk_$F $m 2>&1 | grep -iE "^ERROR|FAIL" | head -5 || true; done
python3 - <<PY
from PIL import Image
a=Image.open('$C/out/chk_${F}_walk1.png').convert('RGB'); b=Image.open('$C/out/chk_${F}_side.png').convert('RGB'); c=Image.open('$C/out/chk_${F}_idle.png').convert('RGB')
o=Image.new('RGB',(3900,1400)); o.paste(c,(0,0)); o.paste(a,(1300,0)); o.paste(b,(2600,0)); o.resize((2400,862)).save('$C/out/chk_$F.jpg',quality=85)
PY
echo done $F

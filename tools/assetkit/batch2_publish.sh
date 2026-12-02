#!/bin/bash
# copy each finished primary fleet (not the dupN alternates) into the game: assets/ships/hostile/
D=/home/claude/hl/assets/ships/hostile; mkdir -p $D
for F in "$@"; do L=$(echo $F | tr A-Z a-z); cp /home/claude/assetwork/work/$L/clean/HL_${F}_*.glb $D/ && echo "published $F $(ls $D/HL_${F}_*.glb | wc -l)"; done

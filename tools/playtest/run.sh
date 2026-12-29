#!/bin/bash
# Plays one ship, station or facility from start to finish by itself and says if it passed. scripts/play_ship.gd does the playing.
#   tools/playtest/run.sh <id> <job> [out folder]
#   ids:  unity_capital (any ship)  unity_random  station_unity  facility_unity_a|b|r      jobs: rescue capture sabotage tour, a station: visit alarm tour
# A list, two at a time (more runs out of memory in the cloud workspace):  xargs -a list -P 2 -L 1 tools/playtest/run.sh
# Pictures, the log and an "ok" file (only when everything passed and the test never had to help) land in <out>/<id>_<job>. A passed one is skipped; delete its folder to play it again.
cd "$(dirname "$0")/../.."; G=${GODOT:-/home/claude/godot/Godot_v4.3-stable_linux.x86_64}; OUT=${3:-/tmp/run}; O=$OUT/$1_$2; [ -f $O/ok ] && exit 0
mkdir -p $O; rm -f $O/*; SK=''; [ $2 = rescue ] || SK=1      # the flight out to a ship is tested once a ship, in its rescue
HL_PLAYSKIP=$SK HL_SHOT_DIR=$O HL_PLAYID=$1 HL_PLAYSHIP=$2 timeout 1500 xvfb-run -a $G --audio-driver Dummy --rendering-driver opengl3 --resolution 915x412 --fixed-fps 30 --path . -- --autotest --quit-after-test > $O/log 2>&1
R=$(grep -a "\[route\] RESULT" $O/log | tail -1); echo "$1 $2 $R $(grep -a 'helped by' $O/log | sed 's/.*helped/helped/')" | tee -a $OUT/results.txt
echo "$R" | grep -qE "RESULT ([0-9]+)/\1 PASS" && ! grep -a "helped by" $O/log | grep -qv never && touch $O/ok; true

#!/bin/bash
# intake.sh : every staged batch-2 fleet GLB: hash check, extract to work/<name>/raw, delete the staged copy (the
# original stays on the PC, untouched), then the faction chain. dupN alternates get their own work dir (<faction>_dupN).
U=/mnt/user-data/uploads/Homelancer_Fleet_GLBs; A=/home/claude/assetwork; LOG=$A/intake.log
for g in $U/HL_*_Fleet*.glb; do
  [ -f "$g" ] || continue
  b=$(basename $g); exp=$(grep " $b\$" $A/kit2/hashes.txt | cut -d' ' -f1); sz=0
  [ -n "$exp" ] || continue   # (not in the batch-2 list: an older upload)
  while [ "$(stat -c%s $g)" != "$sz" ]; do sz=$(stat -c%s $g); sleep 3; done
  got=$(sha256sum $g | cut -d' ' -f1)
  if [ "$got" != "$exp" ]; then echo "HASH MISMATCH $b $got" >> $LOG; continue; fi
  n=${b#HL_}; n=${n%.glb}; F=${n%%_Fleet*}; dup=${n#*_Fleet}; dup=${dup#_}
  name=$F; [ -n "$dup" ] && name=${F}_$dup
  w=$A/work/$(echo $name | tr A-Z a-z)
  python3 -I $A/kit/extract_plain.py $g $w/raw > /dev/null && rm -f $g
  echo "HASH OK $b" >> $LOG
  ds=1; case $F in EnforcerSyndicate|Gadversee|HollowRequiem|NetherCourt) ds=0;; esac   # (real green paint: keep it)
  $A/kit2/run_faction.sh $name $ds > $w.run.log 2>&1 && echo "DONE $name" >> $LOG || echo "FAILED $name" >> $LOG
done

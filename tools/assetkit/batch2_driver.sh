#!/bin/bash
# keeps processing: reruns listed in rerun.txt, then any staged fleet; stops when STOP exists
A=/home/claude/assetwork; cd $A
while [ ! -f $A/STOP ]; do
  if ! pgrep -f "run_faction.sh|intake.sh" > /dev/null; then
    if [ -s rerun.txt ]; then
      f=$(head -1 rerun.txt); sed -i 1d rerun.txt
      ds=1; case $f in EnforcerSyndicate*|Gadversee*|HollowRequiem*|NetherCourt*) ds=0;; esac
      kit2/run_faction.sh $f $ds > work/$(echo $f|tr A-Z a-z).run.log 2>&1 && echo "DONE $f (rerun)" >> intake.log || echo "FAILED $f (rerun)" >> intake.log
      continue
    fi
    ls /mnt/user-data/uploads/Homelancer_Fleet_GLBs/HL_*.glb 2>/dev/null | grep -qvE "Covenant|Savagers|Solarion|Solrath_Fleet.glb" && kit2/intake.sh
  fi
  sleep 5
done

#!/bin/bash
# RVC fix round 2 — hubert salvage test + rmvpe state report. Run via messenger.
PART=${1:-all}
HUB=/mnt/workspace/RVC/assets/hubert/hubert_base.pt
RMV=/mnt/workspace/RVC/assets/rmvpe/rmvpe.pt
HUB_SIZE=189507909
RMV_SIZE=181184272
echo "=== RVC FIX2 part=$PART ==="

if [ "$PART" = "salvage" ] || [ "$PART" = "all" ]; then
  echo "--- hubert salvage: current size $(stat -c%s "$HUB" 2>/dev/null), true size $HUB_SIZE"
  cp "$HUB" /tmp/hubert_test.pt
  truncate -s $HUB_SIZE /tmp/hubert_test.pt
  if python3 -c "import zipfile,sys; z=zipfile.ZipFile('/tmp/hubert_test.pt'); print('entries', len(z.namelist())); sys.exit(0 if z.testzip() is None else 1)"; then
    mv /tmp/hubert_test.pt "$HUB"
    echo "HUBERT_SALVAGED ok, now $(stat -c%s "$HUB") bytes"
  else
    echo "HUBERT_SALVAGE_FAILED - truncated copy did not pass CRC"
    rm -f /tmp/hubert_test.pt
  fi
  ls -la /mnt/workspace/RVC/assets/hubert/
  echo SALVAGE_DONE
fi

if [ "$PART" = "rmvpe" ] || [ "$PART" = "all" ]; then
  cur=$(stat -c%s "$RMV" 2>/dev/null || echo 0)
  echo "--- rmvpe current size $cur, true size $RMV_SIZE"
  if [ "$cur" = "$RMV_SIZE" ]; then
    if python3 -c "import zipfile,sys; z=zipfile.ZipFile('$RMV'); print('entries', len(z.namelist())); sys.exit(0 if z.testzip() is None else 1)"; then
      echo "RMVPE_ALREADY_OK"
    else
      echo "RMVPE_FULLSIZE_BUT_CORRUPT"
    fi
  else
    echo "RMVPE_INCOMPLETE"
  fi
  ls -la /mnt/workspace/RVC/assets/rmvpe/
  echo RMVPE_REPORT_DONE
fi
echo "=== END ==="

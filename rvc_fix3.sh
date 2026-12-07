#!/bin/bash
# RVC fix round 3 — kill orphaned download processes, re-copy and re-verify weights.
DS=/mnt/workspace/messenger/ds
HUB=/mnt/workspace/RVC/assets/hubert/hubert_base.pt
RMV=/mnt/workspace/RVC/assets/rmvpe/rmvpe.pt
echo "=== RVC FIX3 ==="
pkill -f hf-mirror
sleep 2
pgrep -af curl || echo NO_CURL_RUNNING

verify() {
  python3 -c "
import zipfile, sys, os
path, want = sys.argv[1], int(sys.argv[2])
got = os.path.getsize(path)
print(path, 'size', got, 'want', want)
if got != want:
    sys.exit(1)
z = zipfile.ZipFile(path)
sys.exit(0 if z.testzip() is None else 1)
" "$1" "$2"
}

if verify "$HUB" 189507909; then
  echo HUBERT_OK
else
  cp -f $DS/hubert_base.pt "$HUB"
  verify "$HUB" 189507909 && echo HUBERT_OK_AFTER_COPY || echo HUBERT_STILL_BAD
fi

if verify "$RMV" 181184272; then
  echo RMVPE_OK
else
  cp -f $DS/rmvpe.pt "$RMV"
  verify "$RMV" 181184272 && echo RMVPE_OK_AFTER_COPY || echo RMVPE_STILL_BAD
fi

ls -la /mnt/workspace/RVC/assets/hubert /mnt/workspace/RVC/assets/rmvpe
echo FIX3_DONE

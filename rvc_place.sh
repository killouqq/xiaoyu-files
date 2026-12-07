#!/bin/bash
# Place the pristine weights from the dataset download dir into RVC and verify.
DS=/mnt/workspace/messenger/ds
HUB=/mnt/workspace/RVC/assets/hubert/hubert_base.pt
RMV=/mnt/workspace/RVC/assets/rmvpe/rmvpe.pt
HUB_SIZE=189507909
RMV_SIZE=181184272
echo "=== RVC PLACE ==="
ls -la $DS/*.pt 2>/dev/null
echo "--- fairseq usage in repo code:"
grep -rn fairseq /mnt/workspace/RVC --include=*.py | head -5
echo "(empty above = repo never imports fairseq)"

check() {
  f=$1; want=$2; name=$3
  got=$(stat -c%s "$f" 2>/dev/null || echo 0)
  echo "$name size: $got (want $want)"
  if [ "$got" = "$want" ] && python3 -c "import zipfile,sys; z=zipfile.ZipFile('$f'); sys.exit(0 if z.testzip() is None else 1)"; then
    echo "$name OK"
    return 0
  fi
  echo "$name BAD"
    return 1
}

ok=1
if [ -f $DS/hubert_base.pt ]; then cp -f $DS/hubert_base.pt "$HUB"; else echo "hubert missing from dataset download"; fi
if [ -f $DS/rmvpe.pt ]; then cp -f $DS/rmvpe.pt "$RMV"; else echo "rmvpe missing from dataset download"; fi
check "$HUB" $HUB_SIZE hubert || ok=0
check "$RMV" $RMV_SIZE rmvpe || ok=0
if [ $ok = 1 ]; then echo PLACE_ALL_OK; else echo PLACE_INCOMPLETE; fi
echo "=== END ==="

#!/bin/bash
# Place round 2: training base models + UVR5 vocal model, verify each.
DS=/mnt/workspace/messenger/ds
echo "=== RVC PLACE2 ==="
ls -la $DS/*.pth 2>/dev/null

verify() {
  python3 -c "
import zipfile, sys, os
path, want = sys.argv[1], int(sys.argv[2])
got = os.path.getsize(path) if os.path.exists(path) else -1
print(path, 'size', got, 'want', want)
if got != want:
    sys.exit(1)
z = zipfile.ZipFile(path)
sys.exit(0 if z.testzip() is None else 1)
" "$1" "$2"
}

place() {
  src=$DS/$1; dst=$2/$1; want=$3; name=$4
  mkdir -p "$2"
  if [ -f "$src" ]; then cp -f "$src" "$dst"; else echo "$name SOURCE_MISSING"; fi
  if verify "$dst" "$want"; then echo "$name OK"; else echo "$name BAD"; fi
}

place f0G48k.pth /mnt/workspace/RVC/assets/pretrained_v2 75465569 F0G48K
place f0D48k.pth /mnt/workspace/RVC/assets/pretrained_v2 142875703 F0D48K
place HP5_only_main_vocal.pth /mnt/workspace/RVC/assets/uvr5_weights 63454827 HP5VOCAL
echo PLACE2_DONE
echo "=== END ==="

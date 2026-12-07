#!/bin/bash
# Full pre-flight check for the RVC pipeline. Fixes the numpy/numba pin, then
# verifies imports, files, GPU, pymss, disk. Prints PASS/FAIL per check.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1

echo "=== FIX NUMPY ==="
python3 -m pip install "numpy<2.5" > /tmp/pip_numpy.log 2>&1; echo "pip rc=$?"
python3 -c "import numpy; print('numpy', numpy.__version__)"
python3 -c "import numba; print('numba OK', numba.__version__)" 2>&1 | tail -1

echo "=== IMPORT CHECKS ==="
for m in infer.audio infer.hubert infer.rmvpe infer.fcpe train.data_utils train.mel_processing train.losses train.process_ckpt; do
  if python3 -c "import $m" 2>/tmp/imperr.txt; then echo "PASS import $m"; else echo "FAIL import $m -> $(tail -1 /tmp/imperr.txt)"; fi
done

echo "=== SCRIPT COMPILE CHECKS ==="
for s in train/preprocess.py train/dataset/extract_f0.py train/dataset/extract_hubert_feature.py train/train.py train/train_index.py infer/cli.py; do
  if python3 -m py_compile "$s" 2>/tmp/cerr.txt; then echo "PASS compile $s"; else echo "FAIL compile $s -> $(tail -1 /tmp/cerr.txt)"; fi
done

echo "=== FILE CHECKS ==="
chk() { if [ -f "$1" ]; then echo "PASS $1 $(stat -c%s "$1")"; else echo "FAIL missing $1"; fi; }
chk assets/hubert/hubert_base.pt
chk assets/rmvpe/rmvpe.pt
chk assets/pretrained_v2/f0G48k.pth
chk assets/pretrained_v2/f0D48k.pth
chk configs/v2/48k.json
chk /mnt/workspace/trainset/ref2.flac
chk /mnt/workspace/trainset/ref3.flac
chk /mnt/workspace/song.mp3

echo "=== GPU ==="
python3 -c "import torch; print('cuda', torch.cuda.is_available(), torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'none')"

echo "=== PYMSS ==="
PYTHONPATH=/mnt/workspace/RVC:/mnt/workspace/RVC/tools python3 -m tools.pymss.cli list 2>&1 | head -40

echo "=== CLEAN STALE EXP ==="
rm -rf $RVC/logs/mama && echo "logs/mama cleaned"

echo "=== DISK ==="
df -h /mnt/workspace | tail -1
echo VERIFY_DONE

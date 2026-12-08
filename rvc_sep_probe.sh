#!/bin/bash
# Separation pre-flight probe: verify every input the separation stage needs,
# and dump pymss's model list + download/infer help so the real run uses
# exact model names and syntax. Read-only; changes nothing.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC:/mnt/workspace/RVC/tools
cd $RVC || exit 1
echo "=== FILES ==="
ls -la /mnt/workspace/song.mp3 assets/weights/mama.pth 2>&1
ls -la assets/indices/ logs/mama/*.index 2>&1
ls assets/hubert_base/ 2>&1
ls -la assets/rmvpe/rmvpe.pt 2>&1
echo "=== DISK ==="
df -h /mnt/workspace | tail -1
echo "=== PYMSS LIST ==="
python3 -m tools.pymss.cli list 2>&1 | head -80
echo "=== PYMSS DOWNLOAD HELP ==="
python3 -m tools.pymss.cli download --help 2>&1
echo "=== PYMSS INFER HELP ==="
python3 -m tools.pymss.cli infer --help 2>&1 | head -40
echo "=== PYMSS WEIGHTS DIR ==="
ls -la assets/pymss_weights/ 2>&1
echo "=== INFER CLI HELP ==="
python3 infer/cli.py --help 2>&1 | head -30
echo PROBE_DONE

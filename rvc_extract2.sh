#!/bin/bash
# Export the inference .pth from G_750.pth — correct signature this time (path, name, sr, info, version).
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1
mkdir -p assets/weights
python3 - <<'PYEOF'
import traceback
try:
    from train.process_ckpt import extract_small_model
    r = extract_small_model("logs/mama/G_750.pth", "mama", "48k", "150 epochs, ref 3.5min", "v2")
    print("extract_small_model returned:", r)
except Exception:
    traceback.print_exc()
PYEOF
ls -la assets/weights/
echo EXTRACT2_DONE

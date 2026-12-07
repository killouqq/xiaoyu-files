#!/bin/bash
# Export the inference .pth from the final training checkpoint G_750.pth.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1
mkdir -p assets/weights assets/indices
ls -la logs/mama/G_750.pth
python3 - <<'PYEOF'
import traceback
try:
    from train.process_ckpt import extract_small_model
    r = extract_small_model("logs/mama/G_750.pth", "mama", "48k", "v2")
    print("extract_small_model returned:", r)
except Exception:
    traceback.print_exc()
    print("--- process_ckpt API:")
    import train.process_ckpt as pc
    print([n for n in dir(pc) if not n.startswith("_")])
PYEOF
ls -la assets/weights/
echo EXTRACT_MODEL_DONE

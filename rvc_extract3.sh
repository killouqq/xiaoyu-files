#!/bin/bash
# Export the inference .pth from G_750.pth — v3: read the real signature first,
# then call extract_small_model with keyword args matched by parameter name.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1
mkdir -p assets/weights
python3 - <<'PYEOF'
import inspect, traceback
try:
    from train.process_ckpt import extract_small_model
    sig = inspect.signature(extract_small_model)
    print("SIGNATURE:", sig)
    vals = {
        "path": "logs/mama/G_750.pth",
        "name": "mama",
        "sr": "48k",
        "info": "150 epochs, ref 3.5min",
        "version": "v2",
        "if_f0": 1,
        "f0": 1,
    }
    kwargs = {}
    missing = []
    for pname, p in sig.parameters.items():
        if p.kind in (inspect.Parameter.VAR_POSITIONAL, inspect.Parameter.VAR_KEYWORD):
            continue
        if pname in vals:
            kwargs[pname] = vals[pname]
        elif p.default is inspect.Parameter.empty:
            missing.append(pname)
    print("KWARGS:", kwargs)
    print("MISSING_REQUIRED:", missing)
    if not missing:
        r = extract_small_model(**kwargs)
        print("extract_small_model returned:", r)
    else:
        print("NOT CALLING: unknown required params")
except Exception:
    traceback.print_exc()
PYEOF
ls -la assets/weights/
echo EXTRACT3_DONE

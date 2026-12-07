#!/bin/bash
# RVC pipeline v3 — deps auto-fix loop, config.json copy, then prep/extract/train/index.
# Phases: deps | prep | extract | train | index
RVC=/mnt/workspace/RVC
EXP=mama
LOGDIR=$RVC/logs/$EXP
PHASE=$1
export PYTHONPATH=/mnt/workspace/RVC

cfgval() {
  v=$(grep "^$1 " /mnt/workspace/rvc_probe.txt 2>/dev/null | awk '{print $2}')
  if [ -z "$v" ]; then echo "$2"; else echo "$v"; fi
}

deps() {
  echo "=== DEPS AUTOFIX ==="
  cd $RVC || exit 1
  python3 -m pip install ffmpeg-python > /tmp/pip_ffmpeg.log 2>&1; echo "ffmpeg-python pip rc=$?"
  cat > /tmp/depfix.py <<'PYEOF'
import subprocess, sys, re
MAP = {"ffmpeg": "ffmpeg-python", "cv2": "opencv-python-headless", "sklearn": "scikit-learn",
       "PIL": "Pillow", "yaml": "PyYAML", "parselmouth": "praat-parselmouth", "faiss": "faiss-cpu"}
TARGETS = ["infer.audio", "infer.hubert", "infer.rmvpe", "infer.fcpe",
           "train.data_utils", "train.mel_processing", "train.losses", "train.process_ckpt"]
def missing(mod):
    r = subprocess.run([sys.executable, "-c", "import " + mod], capture_output=True, text=True)
    if r.returncode == 0:
        return None
    m = re.search(r"No module named '([\w\.]+)'", r.stderr)
    if m:
        return m.group(1).split(".")[0]
    print("IMPORT_FAIL", mod, r.stderr.strip().splitlines()[-1] if r.stderr.strip() else "?")
    return "?"
for rnd in range(8):
    need = {}
    for t in TARGETS:
        miss = missing(t)
        if miss and miss != "?":
            need[miss] = MAP.get(miss, miss)
    if not need:
        break
    print("round", rnd, "installing:", sorted(set(need.values())))
    subprocess.run([sys.executable, "-m", "pip", "install"] + sorted(set(need.values())))
for t in TARGETS:
    print("FINAL", t, "OK" if missing(t) is None else "STILL_FAILING")
PYEOF
  timeout 1200 python3 /tmp/depfix.py 2>&1 | tail -30
  echo DEPS_DONE
}

prep() {
  echo "=== PREPROCESS v3 ==="
  cd $RVC || exit 1
  NP=$(cfgval NOPARALLEL False)
  PER=$(cfgval PER 3.7)
  echo "noparallel=$NP per=$PER"
  python3 -m train.preprocess /mnt/workspace/trainset 48000 8 "$LOGDIR" "$NP" "$PER" > /mnt/workspace/rvc_prep.log 2>&1
  echo "preprocess rc=$?"
  tail -15 /mnt/workspace/rvc_prep.log
  echo "slices:"; ls "$LOGDIR/0_gt_wavs" 2>/dev/null | wc -l
  echo PREP_PHASE_DONE
}

extract() {
  echo "=== EXTRACT v3 ==="
  cd $RVC || exit 1
  mkdir -p "$LOGDIR"
  HALF=$(cfgval IS_HALF True)
  echo "is_half=$HALF"
  python3 -m train.dataset.extract_f0 cuda 1 0 0 "$LOGDIR" "$HALF" > /mnt/workspace/rvc_f0.log 2>&1
  echo "f0 rc=$?"
  tail -5 /mnt/workspace/rvc_f0.log
  python3 -m train.dataset.extract_hubert_feature cuda:0 1 0 0 "$LOGDIR" v2 "$HALF" > /mnt/workspace/rvc_hubert.log 2>&1
  echo "hubert rc=$?"
  tail -5 /mnt/workspace/rvc_hubert.log
  echo "f0 files:"; ls "$LOGDIR/2a_f0" 2>/dev/null | wc -l
  echo "f0nsf files:"; ls "$LOGDIR/2b-f0nsf" 2>/dev/null | wc -l
  echo "feature files:"; ls "$LOGDIR/3_feature768" 2>/dev/null | wc -l
  echo EXTRACT_PHASE_DONE
}

train() {
  echo "=== TRAIN v3 ==="
  cd $RVC || exit 1
  mkdir -p "$LOGDIR"
  cp configs/v2/48k.json "$LOGDIR/config.json" && echo "config.json copied"
  timeout 1500 python3 -m train.train -e "$EXP" -sr 48k -f0 1 -bs 8 -g 0 -te 150 -se 25 -pg assets/pretrained_v2/f0G48k.pth -pd assets/pretrained_v2/f0D48k.pth -l 0 -c 0 -sw 1 -v v2 > /mnt/workspace/rvc_train.log 2>&1
  echo "train rc=$?"
  tail -25 /mnt/workspace/rvc_train.log
  ls -la $RVC/assets/weights/ 2>/dev/null
  ls "$LOGDIR" 2>/dev/null | head -30
  echo TRAIN_PHASE_DONE
}

index() {
  echo "=== INDEX v3 ==="
  cd $RVC || exit 1
  NCPU=$(cfgval N_CPU 8)
  python3 -m train.train_index "$EXP" v2 assets/indices "$NCPU" auto > /mnt/workspace/rvc_index.log 2>&1
  echo "index rc=$?"
  tail -8 /mnt/workspace/rvc_index.log
  ls -la $RVC/assets/indices/ 2>/dev/null
  ls -la $RVC/assets/weights/ 2>/dev/null
  echo "--- pymss cli help:"
  PYTHONPATH=/mnt/workspace/RVC:/mnt/workspace/RVC/tools python3 -m tools.pymss.cli --help 2>&1 | head -30
  PYTHONPATH=/mnt/workspace/RVC:/mnt/workspace/RVC/tools python3 -m tools.pymss.cli download --help 2>&1 | head -25
  PYTHONPATH=/mnt/workspace/RVC:/mnt/workspace/RVC/tools python3 -m tools.pymss.cli infer --help 2>&1 | head -30
  echo INDEX_PHASE_DONE
}

case "$PHASE" in
  deps) deps ;;
  prep) prep ;;
  extract) extract ;;
  train) train ;;
  index) index ;;
  *) echo "unknown phase: $PHASE"; exit 2 ;;
esac

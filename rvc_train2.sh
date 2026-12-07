#!/bin/bash
# RVC training pipeline driver v2 — module-style invocation + PYTHONPATH + missing deps.
# Phases: probe2 | prep | extract | train | index
RVC=/mnt/workspace/RVC
EXP=mama
LOGDIR=$RVC/logs/$EXP
PHASE=$1
export PYTHONPATH=/mnt/workspace/RVC

cfgval() {
  v=$(grep "^$1 " /mnt/workspace/rvc_probe.txt 2>/dev/null | awk '{print $2}')
  if [ -z "$v" ]; then echo "$2"; else echo "$v"; fi
}

probe2() {
  echo "=== PROBE2 ==="
  cd $RVC || exit 1
  python3 -c "from configs.config import Config; c=Config(); print('PYTHON_CMD', c.python_cmd)" 2>&1 | tail -2
  which python3
  python3 -m pip install praat-parselmouth faiss-cpu > /mnt/workspace/rvc_pip.log 2>&1
  echo "pip rc=$?"
  tail -3 /mnt/workspace/rvc_pip.log
  python3 -c "import parselmouth; print('parselmouth OK', parselmouth.__version__)" 2>&1 | tail -1
  python3 -c "import faiss; print('faiss OK')" 2>&1 | tail -1
  echo PROBE2_DONE
}

prep() {
  echo "=== PREPROCESS v2 ==="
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
  echo "=== EXTRACT v2 ==="
  cd $RVC || exit 1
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
  echo "=== TRAIN v2 ==="
  cd $RVC || exit 1
  timeout 1500 python3 -m train.train -e "$EXP" -sr 48k -f0 1 -bs 8 -g 0 -te 150 -se 25 -pg assets/pretrained_v2/f0G48k.pth -pd assets/pretrained_v2/f0D48k.pth -l 0 -c 0 -sw 1 -v v2 > /mnt/workspace/rvc_train.log 2>&1
  echo "train rc=$?"
  tail -25 /mnt/workspace/rvc_train.log
  ls -la $RVC/assets/weights/ 2>/dev/null
  ls "$LOGDIR" 2>/dev/null | head -30
  echo TRAIN_PHASE_DONE
}

index() {
  echo "=== INDEX v2 ==="
  cd $RVC || exit 1
  NCPU=$(cfgval N_CPU 8)
  python3 -m train.train_index "$EXP" v2 assets/indices "$NCPU" auto > /mnt/workspace/rvc_index.log 2>&1
  echo "index rc=$?"
  tail -8 /mnt/workspace/rvc_index.log
  ls -la $RVC/assets/indices/ 2>/dev/null
  ls -la $RVC/assets/weights/ 2>/dev/null
  echo "--- pymss cli help:"
  python3 -m tools.pymss.cli --help 2>&1 | head -30
  python3 -m tools.pymss.cli download --help 2>&1 | head -25
  python3 -m tools.pymss.cli infer --help 2>&1 | head -30
  echo INDEX_PHASE_DONE
}

case "$PHASE" in
  probe2) probe2 ;;
  prep) prep ;;
  extract) extract ;;
  train) train ;;
  index) index ;;
  *) echo "unknown phase: $PHASE"; exit 2 ;;
esac

#!/bin/bash
# RVC training pipeline driver — phases: probe | prep | extract | train | index
RVC=/mnt/workspace/RVC
EXP=mama
LOGDIR=$RVC/logs/$EXP
PHASE=$1

probe() {
  echo "=== PROBE ==="
  cd $RVC || exit 1
  python3 - > /mnt/workspace/rvc_probe.txt 2>&1 <<'PYEOF'
import sys
sys.path.insert(0, '/mnt/workspace/RVC')
done = False
try:
    from configs.config import config
    print('NOPARALLEL', config.noparallel)
    print('PER', config.preprocess_per)
    print('IS_HALF', config.is_half)
    print('DEVICE', config.device)
    print('N_CPU', config.n_cpu)
    done = True
except Exception as e:
    print('IMPORT1_FAIL', repr(e))
if not done:
    try:
        from configs.config import Config
        c = Config()
        print('NOPARALLEL', c.noparallel)
        print('PER', c.preprocess_per)
        print('IS_HALF', c.is_half)
        print('DEVICE', c.device)
        print('N_CPU', c.n_cpu)
        done = True
    except Exception as e:
        print('IMPORT2_FAIL', repr(e))
print('PROBE_DONE', done)
PYEOF
  cat /mnt/workspace/rvc_probe.txt
  mkdir -p /mnt/workspace/trainset
  cp -f /mnt/workspace/ref2_full.flac /mnt/workspace/trainset/ref2.flac
  cp -f /mnt/workspace/ref3_full.flac /mnt/workspace/trainset/ref3.flac
  ls -la /mnt/workspace/trainset
  echo PROBE_PHASE_DONE
}

cfgval() {
  v=$(grep "^$1 " /mnt/workspace/rvc_probe.txt 2>/dev/null | awk '{print $2}')
  if [ -z "$v" ]; then echo "$2"; else echo "$v"; fi
}

prep() {
  echo "=== PREPROCESS ==="
  cd $RVC || exit 1
  NP=$(cfgval NOPARALLEL False)
  PER=$(cfgval PER 3.0)
  echo "noparallel=$NP per=$PER"
  python3 train/preprocess.py /mnt/workspace/trainset 48000 8 "$LOGDIR" "$NP" "$PER" > /mnt/workspace/rvc_prep.log 2>&1
  echo "preprocess rc=$?"
  tail -15 /mnt/workspace/rvc_prep.log
  ls "$LOGDIR/0_gt_wavs" 2>/dev/null | head -20
  ls "$LOGDIR/0_gt_wavs" 2>/dev/null | wc -l
  echo PREP_PHASE_DONE
}

extract() {
  echo "=== EXTRACT ==="
  cd $RVC || exit 1
  HALF=$(cfgval IS_HALF True)
  echo "is_half=$HALF"
  python3 train/dataset/extract_f0.py cuda 1 0 0 "$LOGDIR" "$HALF" > /mnt/workspace/rvc_f0.log 2>&1
  echo "f0 rc=$?"
  tail -5 /mnt/workspace/rvc_f0.log
  python3 train/dataset/extract_hubert_feature.py cuda 1 0 0 "$LOGDIR" v2 "$HALF" > /mnt/workspace/rvc_hubert.log 2>&1
  echo "hubert rc=$?"
  tail -5 /mnt/workspace/rvc_hubert.log
  echo "f0 files:"; ls "$LOGDIR/2a_f0" 2>/dev/null | wc -l
  echo "f0nsf files:"; ls "$LOGDIR/2b-f0nsf" 2>/dev/null | wc -l
  echo "feature files:"; ls "$LOGDIR/3_feature768" 2>/dev/null | wc -l
  echo EXTRACT_PHASE_DONE
}

train() {
  echo "=== TRAIN ==="
  cd $RVC || exit 1
  timeout 1500 python3 train/train.py -e "$EXP" -sr 48k -f0 1 -bs 8 -g 0 -te 150 -se 25 -pg assets/pretrained_v2/f0G48k.pth -pd assets/pretrained_v2/f0D48k.pth -l 0 -c 0 -sw 1 -v v2 > /mnt/workspace/rvc_train.log 2>&1
  echo "train rc=$?"
  tail -25 /mnt/workspace/rvc_train.log
  ls -la $RVC/assets/weights/ 2>/dev/null
  ls "$LOGDIR" | head -30
  echo TRAIN_PHASE_DONE
}

index() {
  echo "=== INDEX ==="
  cd $RVC || exit 1
  NCPU=$(cfgval N_CPU 8)
  python3 train/train_index.py "$EXP" v2 assets/indices "$NCPU" auto > /mnt/workspace/rvc_index.log 2>&1
  echo "index rc=$?"
  tail -8 /mnt/workspace/rvc_index.log
  ls -la $RVC/assets/indices/ 2>/dev/null
  ls -la $RVC/assets/weights/ 2>/dev/null
  echo "--- pymss cli help:"
  python3 tools/pymss/cli.py --help 2>&1 | head -30
  python3 tools/pymss/cli.py download --help 2>&1 | head -25
  python3 tools/pymss/cli.py infer --help 2>&1 | head -30
  echo INDEX_PHASE_DONE
}

case "$PHASE" in
  probe) probe ;;
  prep) prep ;;
  extract) extract ;;
  train) train ;;
  index) index ;;
  *) echo "unknown phase: $PHASE"; exit 2 ;;
esac

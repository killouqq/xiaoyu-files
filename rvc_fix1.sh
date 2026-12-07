#!/bin/bash
# RVC fix round 1 — run via the dataset messenger. Tolerant, reports as it goes.
PART=${1:-all}
echo "=== RVC FIX part=$PART ==="
if [ "$PART" = "deps" ]; then
  pip install -i https://pypi.tuna.tsinghua.edu.cn/simple "setuptools<81" 2>&1 | tail -2
  python3 -c "import librosa, soundfile, faiss, pyworld; print('core deps OK')" 2>&1 | tail -2
  echo "--- fairseq line in repo py312 requirements:"
  grep -i fairseq /mnt/workspace/RVC/requirments_cu128_py312.txt
  SPEC=$(grep -i fairseq /mnt/workspace/RVC/requirments_cu128_py312.txt | head -1 | tr -d '\r')
  echo "installing spec: $SPEC"
  if [ -n "$SPEC" ]; then
    pip install -i https://pypi.tuna.tsinghua.edu.cn/simple "$SPEC" 2>&1 | tail -3
  fi
  python3 -c "import fairseq; print('fairseq OK', fairseq.__version__)" 2>&1 | tail -1
  echo DEPS_DONE
fi
if [ "$PART" = "hubert" ]; then
  curl -L -C - --retry 5 https://hf-mirror.com/lj1995/VoiceConversionWebUI/resolve/main/hubert_base.pt -o /mnt/workspace/RVC/assets/hubert/hubert_base.pt
  ls -la /mnt/workspace/RVC/assets/hubert/
  echo HUBERT_STEP_DONE
fi
if [ "$PART" = "rmvpe" ]; then
  curl -L -C - --retry 5 https://hf-mirror.com/lj1995/VoiceConversionWebUI/resolve/main/rmvpe.pt -o /mnt/workspace/RVC/assets/rmvpe/rmvpe.pt
  ls -la /mnt/workspace/RVC/assets/rmvpe/
  echo RMVPE_STEP_DONE
fi
echo "=== END ==="

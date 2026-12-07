#!/bin/bash
# RVC setup for the ModelScope DSW GPU box — run via the dataset messenger.
# Usage: bash rvc_setup.sh part1|part2 — tolerant of failures, reports as it goes.
PART=${1:-all}
cd /mnt/workspace
echo "=== RVC SETUP part=$PART ==="
python3 -c "import sys, torch; print('python', sys.version.split()[0]); print('torch', torch.__version__, 'cuda', torch.cuda.is_available())"
which conda; ls /opt/conda/envs 2>/dev/null; which python3.10 python3.11 2>/dev/null; echo "--- probe done"

if [ "$PART" = "part1" ] || [ "$PART" = "all" ]; then
  if [ ! -d /mnt/workspace/RVC ]; then
    curl -L --retry 3 https://ghfast.top/https://github.com/RVC-Project/Retrieval-based-Voice-Conversion-WebUI/archive/refs/heads/main.zip -o /mnt/workspace/rvc.zip
    cd /mnt/workspace && unzip -q -o rvc.zip && mv Retrieval-based-Voice-Conversion-WebUI-main RVC
  fi
  echo "--- RVC dir:"; ls /mnt/workspace/RVC | head -20
  pip install -i https://pypi.tuna.tsinghua.edu.cn/simple librosa soundfile faiss-cpu pyworld 2>&1 | tail -3
  echo "--- fairseq attempt (tolerant):"
  pip install -i https://pypi.tuna.tsinghua.edu.cn/simple fairseq==0.12.2 2>&1 | tail -3
  python3 -c "import librosa, soundfile, faiss, pyworld; print('core deps OK')" 2>&1
  python3 -c "import fairseq; print('fairseq OK', fairseq.__version__)" 2>&1 | tail -1
  echo PART1_DONE
fi

if [ "$PART" = "part2" ] || [ "$PART" = "all" ]; then
  mkdir -p /mnt/workspace/RVC/assets/hubert /mnt/workspace/RVC/assets/rmvpe
  curl -L --retry 3 https://hf-mirror.com/lj1995/VoiceConversionWebUI/resolve/main/hubert_base.pt -o /mnt/workspace/RVC/assets/hubert/hubert_base.pt
  curl -L --retry 3 https://hf-mirror.com/lj1995/VoiceConversionWebUI/resolve/main/rmvpe.pt -o /mnt/workspace/RVC/assets/rmvpe/rmvpe.pt
  ls -la /mnt/workspace/RVC/assets/hubert /mnt/workspace/RVC/assets/rmvpe
  echo PART2_DONE
fi
echo "=== END ==="

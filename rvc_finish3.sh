#!/bin/bash
# Final stage v3: full dependency pre-flight in ONE pass (bulk-install the
# known set, probe every import, print OK/MISS), then conversion with an
# auto-retry loop that pip-installs any module the CLI still reports
# missing. No more one-at-a-time discovery across tasks.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1
pip install -q faiss-cpu ffmpeg-python soundfile librosa praat-parselmouth 2>&1 | tail -2
python3 - <<'PYEOF'
import importlib
for m in ["torch","faiss","ffmpeg","soundfile","librosa","parselmouth","numpy","scipy","torchaudio","transformers"]:
    try:
        importlib.import_module(m); print("IMPORT_OK", m)
    except Exception as e:
        print("IMPORT_MISS", m, repr(e)[:120])
PYEOF
VOC=/mnt/workspace/sep_out/song_Vocals.wav
INST=/mnt/workspace/sep_out/song_Instrumental.wav
ls -la "$VOC" "$INST" assets/weights/mama.pth || { echo FINISH_FAIL_INPUT; exit 1; }
INDEX=$(ls assets/indices/added_*.index logs/mama/added_*.index 2>/dev/null | head -1)
echo "INDEX=$INDEX"
mkdir -p /mnt/workspace/conv_out /mnt/workspace/final
CONV=/mnt/workspace/conv_out/mama_vocals.wav
for attempt in 1 2 3 4 5; do
  OUT=$(python3 infer/cli.py --model assets/weights/mama.pth \
    --input "$VOC" --output "$CONV" \
    --f0-method rmvpe ${INDEX:+--index "$INDEX"} --index-rate 0.75 \
    --protect 0.33 --format wav --overwrite 2>&1)
  echo "$OUT" | tail -5
  if [ -s "$CONV" ]; then echo CONV_OK; break; fi
  MOD=$(echo "$OUT" | grep -o "No module named '[A-Za-z_0-9]*'" | head -1 | cut -d"'" -f2)
  if [ -z "$MOD" ]; then echo FINISH_FAIL_CONV_OTHER; break; fi
  case $MOD in
    faiss) PKG=faiss-cpu;;
    ffmpeg) PKG=ffmpeg-python;;
    parselmouth) PKG=praat-parselmouth;;
    *) PKG=$MOD;;
  esac
  echo "missing $MOD -> installing $PKG (attempt $attempt)"
  pip install -q $PKG 2>&1 | tail -1
done
ls -la "$CONV" 2>&1
if [ ! -s "$CONV" ]; then echo FINISH_FAIL_NO_CONV; exit 1; fi
ffprobe -v error -show_entries format=duration -of csv=p=0 "$CONV"
ffmpeg -y -v error -i "$INST" -i "$CONV" \
  -filter_complex "[0:a][1:a]amix=inputs=2:duration=first:dropout_transition=0:normalize=0" \
  -c:a libmp3lame -b:a 320k /mnt/workspace/final/langren_pipa_mama.mp3
ls -la /mnt/workspace/final/
ffprobe -v error -show_entries format=duration -of csv=p=0 /mnt/workspace/final/langren_pipa_mama.mp3
echo FINISH_DONE

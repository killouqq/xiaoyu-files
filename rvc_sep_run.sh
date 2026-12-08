#!/bin/bash
# Separation run: download a dedicated vocal model via pymss (modelscope
# source) into assets/pymss_weights, then separate song.mp3 into stems.
# Self-verifying: prints the vocal models in the registry list, the chosen
# model, and every output file with size + duration.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC:/mnt/workspace/RVC/tools
cd $RVC || exit 1
MD=/mnt/workspace/RVC/assets/pymss_weights
echo "=== VOCAL MODELS IN LIST ==="
python3 -m tools.pymss.cli list 2>/dev/null | awk -F'\t' '$3=="vocal" || $4 ~ /vocal/ {print}' | head -20
MODEL=""
for c in model_bs_roformer_ep_317_sdr_12.9755.ckpt model_bs_roformer_ep_368_sdr_12.9628.ckpt; do
  if [ -f "$MD/$c" ]; then MODEL=$c; break; fi
  echo "trying download: $c"
  python3 -m tools.pymss.cli download --model-dir "$MD" --source modelscope "$c" 2>&1 | tail -3
  if [ -f "$MD/$c" ]; then MODEL=$c; break; fi
done
echo "MODEL=$MODEL"
ls -la "$MD"
if [ -z "$MODEL" ]; then echo SEP_FAIL_NO_MODEL; exit 1; fi
rm -rf /mnt/workspace/sep_out
mkdir -p /mnt/workspace/sep_out
python3 -m tools.pymss.cli infer --model-dir "$MD" --source modelscope --device cuda -i /mnt/workspace/song.mp3 -o /mnt/workspace/sep_out --format wav "$MODEL" 2>&1 | tail -15
echo "=== SEP OUTPUT ==="
find /mnt/workspace/sep_out -type f | while read -r f; do ls -la "$f"; ffprobe -v error -show_entries format=duration -of csv=p=0 "$f"; done
echo SEP_RUN_DONE

#!/bin/bash
# Separation run v2: the ep_317/ep_368 checkpoints are already downloaded
# (they landed in assets/pymss_weights/vocal/vocal_extraction/). Locate the
# ckpt wherever it sits under the weights dir and run pymss infer with
# --model-dir pointing at its real folder.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC:/mnt/workspace/RVC/tools
cd $RVC || exit 1
MD=/mnt/workspace/RVC/assets/pymss_weights
CKPT=$(find "$MD" -name "model_bs_roformer_ep_317_sdr_12.9755.ckpt" 2>/dev/null | head -1)
if [ -z "$CKPT" ]; then
  CKPT=$(find "$MD" -name "model_bs_roformer_ep_368_sdr_12.9628.ckpt" 2>/dev/null | head -1)
fi
echo "CKPT=$CKPT"
ls -la "$CKPT" 2>&1
if [ -z "$CKPT" ]; then echo SEP_FAIL_NO_CKPT; exit 1; fi
MODEL_DIR=$(dirname "$CKPT")
MODEL_NAME=$(basename "$CKPT")
echo "MODEL_DIR=$MODEL_DIR MODEL_NAME=$MODEL_NAME"
rm -rf /mnt/workspace/sep_out
mkdir -p /mnt/workspace/sep_out
python3 -m tools.pymss.cli infer --model-dir "$MODEL_DIR" --source modelscope --device cuda -i /mnt/workspace/song.mp3 -o /mnt/workspace/sep_out --format wav "$MODEL_NAME" 2>&1 | tail -15
echo "=== SEP OUTPUT ==="
find /mnt/workspace/sep_out -type f | while read -r f; do ls -la "$f"; ffprobe -v error -show_entries format=duration -of csv=p=0 "$f"; done
echo SEP_RUN2_DONE

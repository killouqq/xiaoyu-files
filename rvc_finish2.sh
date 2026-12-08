#!/bin/bash
# Final stage v2: same as v1, but first restores the ffmpeg-python package
# the inference CLI needs (missing on this instance) and verifies the import.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1
pip install -q ffmpeg-python 2>&1 | tail -2
python3 -c "import ffmpeg; print('ffmpeg import OK')" || { echo FINISH_FAIL_FFMPEG; exit 1; }
VOC=/mnt/workspace/sep_out/song_Vocals.wav
INST=/mnt/workspace/sep_out/song_Instrumental.wav
ls -la "$VOC" "$INST" assets/weights/mama.pth || { echo FINISH_FAIL_INPUT; exit 1; }
INDEX=$(ls assets/indices/added_*.index logs/mama/added_*.index 2>/dev/null | head -1)
echo "INDEX=$INDEX"
mkdir -p /mnt/workspace/conv_out /mnt/workspace/final
python3 infer/cli.py --model assets/weights/mama.pth \
  --input "$VOC" --output /mnt/workspace/conv_out/mama_vocals.wav \
  --f0-method rmvpe ${INDEX:+--index "$INDEX"} --index-rate 0.75 \
  --protect 0.33 --format wav --overwrite 2>&1 | tail -8
CONV=/mnt/workspace/conv_out/mama_vocals.wav
ls -la "$CONV" 2>&1
if [ ! -s "$CONV" ]; then echo FINISH_FAIL_NO_CONV; exit 1; fi
ffprobe -v error -show_entries format=duration -of csv=p=0 "$CONV"
ffmpeg -y -v error -i "$INST" -i "$CONV" \
  -filter_complex "[0:a][1:a]amix=inputs=2:duration=first:dropout_transition=0:normalize=0" \
  -c:a libmp3lame -b:a 320k /mnt/workspace/final/langren_pipa_mama.mp3
ls -la /mnt/workspace/final/
ffprobe -v error -show_entries format=duration -of csv=p=0 /mnt/workspace/final/langren_pipa_mama.mp3
echo FINISH_DONE

#!/bin/bash
# Place a Transformers-format ContentVec HuBERT where infer/hubert.py wants it:
#   /mnt/workspace/RVC/assets/hubert_base/  (config.json + pytorch_model.bin + preprocessor_config.json)
# Source: HF lengyue233/content-vec-best (pre-converted), via hf-mirror, resumable.
RVC=/mnt/workspace/RVC
DST=$RVC/assets/hubert_base
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1

dl() {
  url=$1; out=$2
  exp=$(curl -sIL "$url" | grep -i '^content-length:' | tail -1 | tr -dc '0-9')
  echo "dl $out expected=${exp:-unknown}"
  for i in 1 2 3 4 5 6; do
    cur=0; [ -f "$out" ] && cur=$(stat -c%s "$out")
    if [ -n "$exp" ] && [ "$cur" = "$exp" ]; then echo "complete: $out ($cur)"; return 0; fi
    timeout 280 curl -sL -C - "$url" -o "$out" || true
  done
  cur=0; [ -f "$out" ] && cur=$(stat -c%s "$out")
  echo "final size $out = $cur (expected ${exp:-unknown})"
  [ -n "$exp" ] && [ "$cur" = "$exp" ]
}

echo "=== PLACE HUBERT (transformers format) ==="
rm -f "$DST"
mkdir -p "$DST"
dl "https://hf-mirror.com/lengyue233/content-vec-best/resolve/main/config.json" "$DST/config.json"
dl "https://hf-mirror.com/facebook/hubert-base-ls960/resolve/main/preprocessor_config.json" "$DST/preprocessor_config.json"
dl "https://hf-mirror.com/lengyue233/content-vec-best/resolve/main/pytorch_model.bin" "$DST/pytorch_model.bin"
echo "dl rc=$?"
ls -la "$DST"

echo "=== VERIFY LOAD ==="
python3 -c "
from infer.hubert import load_hubert_model, hubert_audio_requires_normalization
m = load_hubert_model('cpu')
print('HUBERT_LOAD_OK')
print('normalization:', hubert_audio_requires_normalization())
" 2>&1 | tail -5
echo HUBERT_FIX_DONE

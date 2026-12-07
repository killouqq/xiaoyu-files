#!/bin/bash
# Place the user-uploaded complete pytorch_model.bin and verify the HuBERT load.
RVC=/mnt/workspace/RVC
export PYTHONPATH=/mnt/workspace/RVC
cp /mnt/workspace/messenger/ds/pytorch_model.bin $RVC/assets/hubert_base/pytorch_model.bin
echo "placed size:"
stat -c%s $RVC/assets/hubert_base/pytorch_model.bin
cd $RVC || exit 1
python3 - <<'PYEOF'
from infer.hubert import load_hubert_model
load_hubert_model('cpu')
print('HUBERT_LOAD_OK')
PYEOF
echo HUBERT_PLACE_DONE

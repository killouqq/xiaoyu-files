#!/bin/bash
# Generate logs/mama/filelist.txt from the extracted data (what the WebUI train button does).
RVC=/mnt/workspace/RVC
LOGDIR=$RVC/logs/mama
export PYTHONPATH=/mnt/workspace/RVC
cd $RVC || exit 1
python3 - <<'PYEOF'
import os
logdir = "/mnt/workspace/RVC/logs/mama"
gt = sorted(os.listdir(os.path.join(logdir, "0_gt_wavs")))
def find(d, stem):
    p = os.path.join(logdir, d)
    for f in sorted(os.listdir(p)):
        if f.startswith(stem):
            return os.path.join(p, f)
    return None
lines, missing = [], 0
for f in gt:
    if not f.endswith(".wav"):
        continue
    stem = f[:-4]
    feat = find("3_feature768", stem)
    f0 = find("2a_f0", stem)
    f0nsf = find("2b-f0nsf", stem)
    if not (feat and f0 and f0nsf):
        missing += 1
        print("MISSING parts for", f, feat, f0, f0nsf)
        continue
    lines.append("|".join([os.path.join(logdir, "0_gt_wavs", f), feat, f0, f0nsf, "0"]))
mute = "/mnt/workspace/RVC/logs/mute"
if os.path.isdir(mute):
    mg = os.path.join(mute, "0_gt_wavs")
    if os.path.isdir(mg):
        for f in sorted(os.listdir(mg)):
            if f.endswith(".wav"):
                stem = f[:-4]
                def mfind(d):
                    p = os.path.join(mute, d)
                    for x in sorted(os.listdir(p)):
                        if x.startswith(stem):
                            return os.path.join(p, x)
                    return None
                feat, f0, f0nsf = mfind("3_feature768"), mfind("2a_f0"), mfind("2b-f0nsf")
                if feat and f0 and f0nsf:
                    lines.append("|".join([os.path.join(mg, f), feat, f0, f0nsf, "0"]))
                    print("mute line added:", f)
with open(os.path.join(logdir, "filelist.txt"), "w") as fh:
    fh.write("\n".join(lines) + "\n")
print("filelist lines:", len(lines), "missing:", missing)
PYEOF
wc -l $LOGDIR/filelist.txt
head -2 $LOGDIR/filelist.txt
echo FILELIST_DONE

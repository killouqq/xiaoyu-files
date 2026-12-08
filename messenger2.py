#!/usr/bin/env python3
"""数据集信使 messenger2.py — 瘦身版，2026-12-08。

相对 v1 的两处修复（昨晚导出卡住的根因）：
1. 不再每 60 秒全量拉取整个数据集。v1 的 `modelscope download --dataset
   mikiuliu/ts-transfer` 会把 >1GB 的数据集整个拉一遍，数据集越大越慢，
   导出结果 45 分钟没回来就是卡在这里。v2 只拉 inbox/task.json 一个文件
   （modelscope 1.40.3 的 download 支持位置参数 files；已在本地验证
   --help；若该版本不支持则回落到 --include 'inbox/*'，再回落全量）。
2. 任务可以声明要带回来的文件。v1 只回传 result JSON，导出的 .pth 模型
   文件本身永远回不来。v2 的 task.json 可加 "artifacts": ["相对路径", ...]，
   跑完后逐个上传到数据集 outbox/。导出任务用这个把 mama.pth 和 .index 带回来。

用法（魔搭 GPU 的 JupyterLab 终端里，先停掉旧信使）：
    pkill -f messenger.py; sleep 2
    cd /mnt/workspace && nohup python3 messenger2.py > messenger2.log 2>&1 &
    tail -20 /mnt/workspace/messenger2.log

task.json 约定：
    {"id": "20261208-26",
     "commands": ["..."],
     "artifacts": ["RVC/assets/weights/mama.pth", "RVC/logs/mama/added_xxx.index"]}
artifacts 里可写 glob（如 "RVC/assets/weights/*.pth"）；路径相对 /mnt/workspace。
"""

import glob
import json
import os
import subprocess
import time

DATASET = "mikiuliu/ts-transfer"
WORK = "/mnt/workspace/messenger"
DS_DIR = os.path.join(WORK, "ds")          # 单文件下载落点
INBOX = os.path.join(DS_DIR, "inbox", "task.json")
OUTBOX = os.path.join(WORK, "outbox")
POLL_SECONDS = 60

os.makedirs(OUTBOX, exist_ok=True)
os.makedirs(DS_DIR, exist_ok=True)
done_ids = set()
for name in os.listdir(OUTBOX):
    if name.startswith("result-") and name.endswith(".json"):
        done_ids.add(name[len("result-"):-len(".json")])


def fetch_task():
    """只拉 inbox/task.json 一个文件；返回 task dict 或 None。"""
    # 先删掉上一轮的旧文件，避免读到过期任务
    if os.path.exists(INBOX):
        os.remove(INBOX)
    attempts = [
        # 1) 单文件下载（最省）
        ["modelscope", "download", "--dataset", DATASET,
         "--local_dir", DS_DIR, "inbox/task.json"],
        # 2) --include 回落
        ["modelscope", "download", "--dataset", DATASET,
         "--local_dir", DS_DIR, "--include", "inbox/*"],
    ]
    for cmd in attempts:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        if r.returncode == 0 and os.path.exists(INBOX):
            try:
                with open(INBOX, encoding="utf-8") as f:
                    return json.load(f)
            except Exception as e:
                print("task.json parse error:", repr(e), flush=True)
                return None
        print("fetch attempt failed rc=%s err=%s" % (
            r.returncode, r.stderr[-500:]), flush=True)
    return None


def run_commands(commands):
    logs = []
    for c in commands:
        r = subprocess.run(c, shell=True, capture_output=True,
                           text=True, timeout=1800)
        logs.append({"cmd": c, "returncode": r.returncode,
                     "stdout": r.stdout[-8000:], "stderr": r.stderr[-8000:]})
        if r.returncode != 0:
            break
    return logs


def upload_file(path, path_in_repo):
    """单个文件传回数据集；ms CLI 优先，SDK 兜底（GPU 上已验证过这两条路）。"""
    import shutil
    ms = shutil.which("ms") or shutil.which("modelscope-hub")
    if ms:
        r = subprocess.run(
            [ms, "upload", DATASET, path,
             os.path.dirname(path_in_repo) + "/", "--repo-type", "dataset"],
            capture_output=True, text=True, timeout=900)
        if r.returncode == 0:
            print("ms upload ok:", path_in_repo, flush=True)
            return True
        print("ms upload failed:", r.stderr[-500:], flush=True)
    try:
        from modelscope.hub.api import HubApi
        HubApi().upload_file(
            path_or_fileobj=path,
            path_in_repo=path_in_repo,
            repo_id=DATASET,
            repo_type="dataset",
            commit_message="messenger " + os.path.basename(path_in_repo))
        print("SDK upload ok:", path_in_repo, flush=True)
        return True
    except Exception as e:
        print("SDK upload failed:", path_in_repo, repr(e), flush=True)
    return False


def upload_artifacts(patterns):
    """把 task.json 里 artifacts 声明的文件（支持 glob）传回 outbox/。"""
    uploaded = []
    for pat in patterns or []:
        full = pat if pat.startswith("/") else os.path.join("/mnt/workspace", pat)
        for path in sorted(glob.glob(full)):
            if not os.path.isfile(path):
                continue
            dest = "outbox/" + os.path.basename(path)
            ok = upload_file(path, dest)
            uploaded.append({"file": path,
                             "size": os.path.getsize(path),
                             "dest": dest, "ok": ok})
    return uploaded


def main():
    print("messenger2 started, polling every %ss, single-file fetch" % POLL_SECONDS,
          flush=True)
    while True:
        try:
            task = fetch_task()
            if task:
                tid = str(task.get("id", ""))
                if tid and tid not in done_ids:
                    print("new task:", tid, flush=True)
                    result = {"id": tid,
                              "logs": run_commands(task.get("commands", []))}
                    result["artifacts"] = upload_artifacts(
                        task.get("artifacts", []))
                    out = os.path.join(OUTBOX, "result-%s.json" % tid)
                    with open(out, "w", encoding="utf-8") as f:
                        json.dump(result, f, ensure_ascii=False, indent=2)
                    done_ids.add(tid)
                    upload_file(out, "outbox/" + os.path.basename(out))
                    print("task done:", tid, flush=True)
        except Exception as e:
            print("poll error:", repr(e), flush=True)
        time.sleep(POLL_SECONDS)


if __name__ == "__main__":
    main()

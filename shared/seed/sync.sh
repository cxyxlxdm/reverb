#!/bin/bash
#
# 把内置精选清单分发到四端资源目录。
#
# 为什么要复制而不是引用:各套构建体系(gradle assets / SPM+package.sh)
# 都要求资源在各自的目录树里,软链在打包环节不可靠(会被解引用或直接漏掉)。
# 所以规范副本在 shared/seed/,各端留一份**由本脚本生成**的拷贝,一起入库。
#
# 用法:
#   ./sync.sh            分发
#   ./sync.sh --check    只校验各端副本与规范副本是否一致(CI/提交前用),不写文件
#
# 改清单的正确顺序:python3 gen-seed.py → ./sync.sh → 把规范副本与各端拷贝一起提交
#
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(cd ../.. && pwd)"

SRC="seed_podcasts.json"
[ -f "$SRC" ] || { echo "✗ 缺 $SRC,先跑 python3 gen-seed.py"; exit 1; }

# 目标路径:四端的「随包资源」约定位置。SeedCatalog.ets 本来就按
# `resources/rawfile/seed_podcasts.json` 读,这份文件补齐后鸿蒙首屏也有兜底清单。
# 2026-12-04 起不再分发应用商店,原先为审核做的渠道隔离全部撤销(H314);
# 四端统一打包同一份清单,feed_alternates.json 仍作为独立的候选源映射保留。
TARGETS=(
  "$ROOT/android/app/src/main/assets/seed_podcasts.json"
  "$ROOT/macos/Resources/seed_podcasts.json"
  "$ROOT/ios/Resources/seed_podcasts.json"
  "$ROOT/harmony/entry/src/main/resources/rawfile/seed_podcasts.json"
)

CHECK=0
[ "${1:-}" = "--check" ] && CHECK=1

SRC_MD5=$(md5 -q "$SRC")
FAIL=0

for t in "${TARGETS[@]}"; do
  rel="${t#"$ROOT"/}"
  if [ "$CHECK" = "1" ]; then
    if [ ! -f "$t" ]; then
      echo "✗ 缺失  $rel"; FAIL=1
    elif [ "$(md5 -q "$t")" != "$SRC_MD5" ]; then
      echo "✗ 不一致 $rel"; FAIL=1
    else
      echo "✓ 一致  $rel"
    fi
  else
    mkdir -p "$(dirname "$t")"
    cp "$SRC" "$t"
    echo "→ $rel"
  fi
done

# 候选源映射:只有 "地址 → 可请求的候选源数组",与完整清单分开存,
# 仅用于主源被平台拦截时换源(H311)。两个来源:
#   1) altFeeds —— 同一节目的备用源
#   2) aliases  —— 小宇宙原始地址反查到替换源(H318),否则从 Apple 榜单点进去
#      拿到的仍是 xyzfm 地址,映射里查不到任何替代源
HM_MAP="$ROOT/harmony/entry/src/main/resources/rawfile/feed_alternates.json"
python3 - "$SRC" "$HM_MAP" <<'PY'
import json, sys
src, out = sys.argv[1], sys.argv[2]
with open(src, encoding="utf-8") as f:
    data = json.load(f)
m = {}
for entries in data.get("lists", {}).values():
    for e in entries:
        alts = e.get("altFeeds") or []
        if alts:
            m[e["feedUrl"]] = alts
        for a in e.get("aliases") or []:
            if a and a != e["feedUrl"]:
                m[a] = [e["feedUrl"]]
with open(out, "w", encoding="utf-8") as f:
    json.dump(m, f, ensure_ascii=False, indent=1, sort_keys=True)
    f.write("\n")
print(f"→ 鸿蒙候选源映射 {len(m)} 条: {out}")
PY

if [ "$CHECK" = "1" ]; then
  [ "$FAIL" = "0" ] && echo "✓ 各端副本与 shared/seed/$SRC 一致" || {
    echo "✗ 有副本不一致,请跑 ./sync.sh 重新分发"; exit 1; }
else
  echo "✓ 已分发($(( $(stat -f%z "$SRC") / 1024 )) KB × ${#TARGETS[@]})"
fi

#!/bin/bash
set -euo pipefail
root=/var/www/cxyxl.cn/html/reverb
test "$(sha256sum "$root/index.html" | cut -d' ' -f1)" = '57410bfcd108af3a2f8ac63798b8650d11d1e9eb7d8dbd7aae36baed1bf631c0'
test ! -e "$root/alpha.html"
curl -fsS --resolve cxyxl.cn:443:127.0.0.1 -H 'X-Reverb: alpha' https://cxyxl.cn/reverb/alpha-api | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d["state"]=="ready" and d["remaining"]==50 and not d["code"]'
for f in alpha.html index.html; do
  tmp=$(mktemp "$root/.alpha-XXXXXXXX")
  install -m 0644 "$f" "$tmp"
  mv "$tmp" "$root/$f"
done
sha256sum "$root/index.html" "$root/alpha.html"

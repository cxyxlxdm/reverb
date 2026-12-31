#!/bin/bash
# Run from private staging directory with the two CSVs on stdin.
set -euo pipefail
umask 077
conf=/etc/nginx/sites-available/cxyxl.cn
root=/var/www/cxyxl.cn/html/reverb
backup=$(mktemp -d /var/backups/reverb-alpha.XXXXXXXX)
echo "Backup $backup"
cp -p "$conf" "$backup/nginx"
cp -p "$root/index.html" "$backup/index.html"
test "$(sha256sum "$root/index.html" | cut -d' ' -f1)" = '57410bfcd108af3a2f8ac63798b8650d11d1e9eb7d8dbd7aae36baed1bf631c0'
test ! -e "$root/alpha.html"
grep -q '^    root /var/www/cxyxl.cn/html;' "$conf"
if ! id reverb-promo >/dev/null 2>&1; then
  useradd --system -M -d /var/lib/reverb-promo -s /usr/sbin/nologin reverb-promo
fi
install -d -m 0700 -o reverb-promo -g reverb-promo /var/lib/reverb-promo
install -d -m 0755 /opt/reverb-promo
install -m 0644 server.py nginx.inc limits.conf /opt/reverb-promo/
install -m 0644 reverb-promo.service reverb-promo.socket /etc/systemd/system/
runuser -u reverb-promo -- python3 -I /opt/reverb-promo/server.py seed
systemctl daemon-reload
systemctl enable --now reverb-promo.socket
systemctl restart reverb-promo.service
curl -fsS --unix-socket /run/reverb-promo.sock -H 'X-Reverb: alpha' http://localhost/reverb/alpha-api
if ! grep -q '/opt/reverb-promo/nginx.inc' "$conf"; then
  sed -i '1i include /opt/reverb-promo/limits.conf;
  /^    root \/var\/www\/cxyxl.cn\/html;/a\    include /opt/reverb-promo/nginx.inc;
  ' "$conf"
fi
if ! nginx -t || ! systemctl reload nginx; then
  cp -p "$backup/nginx" "$conf"
  exit 1
fi

#!/bin/bash
# FLIXO TV: the server takes new versions of 9100.az/tv.apk from GitHub by itself (run once, as root)
set -e
command -v git >/dev/null || apt-get install -y git
command -v curl >/dev/null || apt-get install -y curl
DIR="${FLIXO_TV_DIR:-/var/www/firdovsi/data/www/9100.az}"
if [ ! -d "$DIR" ]; then
  echo "Нет папки $DIR. Пришлите это сообщение Claude."; exit 1
fi

cat > /usr/local/bin/flixo-tv-update <<'UPD'
#!/bin/bash
set -e
DIR="$1"
REPO=behbudoff/flixo
SHA=$(git ls-remote "https://github.com/$REPO" refs/heads/main | cut -f1)
[ -n "$SHA" ] || exit 0
[ "$(cat "$DIR/.tv-version" 2>/dev/null)" = "$SHA" ] && exit 0
TMP=$(mktemp -d "$DIR/.tv-tmp.XXXXXX")
trap 'rm -rf "$TMP"' EXIT
for f in tv.apk tv.json; do
  curl -fsSL --max-time 300 -o "$TMP/$f" "https://raw.githubusercontent.com/$REPO/$SHA/tv/$f"
done
# the APK goes first, so that a TV never sees a new number before the new file
for f in tv.apk tv.json; do
  chmod 644 "$TMP/$f"
  chown --reference="$DIR" "$TMP/$f" 2>/dev/null || true
  mv -f "$TMP/$f" "$DIR/$f"
done
echo "$SHA" > "$DIR/.tv-version"
echo "FLIXO TV обновлён: $SHA"
UPD
chmod 755 /usr/local/bin/flixo-tv-update

flock -n /tmp/flixo-tv.lock /usr/local/bin/flixo-tv-update "$DIR"
printf '*/2 * * * * root flock -n /tmp/flixo-tv.lock /usr/local/bin/flixo-tv-update "%s" >/dev/null 2>&1\n' "$DIR" > /etc/cron.d/flixo-tv
chmod 644 /etc/cron.d/flixo-tv
echo "ГОТОВО. Ссылка: https://9100.az/tv.apk. Сервер проверяет обновления каждые 2 минуты."

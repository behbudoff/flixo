#!/bin/bash
# FLIXO: the server takes new versions from GitHub by itself (run once, as root)
set -e
command -v git >/dev/null || apt-get install -y git
command -v curl >/dev/null || apt-get install -y curl
DIR="${FLIXO_DIR:-$(find /var/www /home /www /srv -type f -path '*/flixo/update.json' 2>/dev/null | xargs -r grep -l 'behbudov.ru/flixo' | xargs -r -n1 dirname)}"
if [ "$(printf '%s\n' "$DIR" | grep -c .)" != 1 ]; then
  echo "Не нашла одну папку flixo. Найдено:"; echo "$DIR"
  echo "Пришлите это сообщение Claude."; exit 1
fi

cat > /usr/local/bin/flixo-update <<'UPD'
#!/bin/bash
set -e
DIR="$1"
REPO=behbudoff/flixo
SHA=$(git ls-remote "https://github.com/$REPO" refs/heads/main | cut -f1)
[ -n "$SHA" ] || exit 0
[ "$(cat "$DIR/.version" 2>/dev/null)" = "$SHA" ] && exit 0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
FILES="FLIXO.apk logo.png index.html update.json"
for f in $FILES; do
  curl -fsSL --max-time 300 -o "$TMP/$f" "https://raw.githubusercontent.com/$REPO/$SHA/$f"
done
for f in $FILES; do
  chmod 644 "$TMP/$f"
  chown --reference="$DIR" "$TMP/$f" 2>/dev/null || true
  mv -f "$TMP/$f" "$DIR/$f"
done
echo "$SHA" > "$DIR/.version"
echo "FLIXO обновлён: $SHA"
UPD
chmod 755 /usr/local/bin/flixo-update

flock -n /tmp/flixo.lock /usr/local/bin/flixo-update "$DIR"
printf '*/2 * * * * root flock -n /tmp/flixo.lock /usr/local/bin/flixo-update "%s" >/dev/null 2>&1\n' "$DIR" > /etc/cron.d/flixo
chmod 644 /etc/cron.d/flixo
echo "ГОТОВО. Папка: $DIR. Сервер проверяет обновления каждые 2 минуты."

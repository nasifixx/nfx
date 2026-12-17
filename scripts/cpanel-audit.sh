#!/usr/bin/env bash

set -u
umask 077

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

LOG_DIR="$HOME/NFX_DEPLOYMENT_LOGS"

mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"

REPORT="$LOG_DIR/V32_SERVER_AUDIT.txt"

{
echo "========================================"
echo " NASIFIXX ACTUAL HOSTING AUDIT V32"
echo "========================================"

echo "===== ACCOUNT ====="

whoami
hostname -f
pwd

echo "===== GIT VERSION ====="

git log -1 --oneline

echo "===== PHP INSTALLATIONS ====="

for BIN in \
    /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/cpanel/ea-php84/root/usr/bin/php \
    /opt/alt/php85/usr/bin/php \
    /opt/alt/php84/usr/bin/php \
    /usr/local/bin/php \
    /usr/bin/php
do
    if [ -x "$BIN" ]; then
        echo "PHP: $BIN"
        "$BIN" -v | head -1
        "$BIN" -m | grep -Ei 'pdo|mysql|mbstring|openssl|fileinfo'
    fi
done

echo "===== REQUIRED FILES ====="

for FILE in \
    .env \
    .env.example \
    composer.json \
    composer.lock \
    vendor/autoload.php \
    public/index.php \
    public/.htaccess \
    public/build/manifest.json \
    bootstrap/app.php
do
    if [ -f "$FILE" ]; then
        stat -c 'FOUND: %a %n' "$FILE"
    else
        echo "MISSING: $FILE"
    fi
done

echo "===== COMPOSER ====="

command -v composer || true

echo "===== STORAGE ====="

for DIR in storage storage/logs bootstrap/cache public
do
    if [ -d "$DIR" ]; then
        stat -c '%a %n' "$DIR"

        if [ -w "$DIR" ]; then
            echo "Writable: YES"
        else
            echo "Writable: NO"
        fi
    fi
done

echo "===== ERROR LOG LOCATIONS ====="

for FILE in \
    error_log \
    public/error_log \
    storage/logs/laravel.log
do
    if [ -f "$FILE" ]; then
        echo "FOUND: $ROOT/$FILE"
    fi
done

echo "========================================"
echo " HOSTING AUDIT COMPLETE"
echo "========================================"

} > "$REPORT" 2>&1

chmod 600 "$REPORT"

echo "Private audit report: $REPORT"

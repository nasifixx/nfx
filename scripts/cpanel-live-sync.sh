#!/usr/bin/env bash

set -Eeuo pipefail
umask 022

SOURCE="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="/home/himelinc/test.nasifixx.com"

LOG_DIR="$HOME/NFX_DEPLOYMENT_LOGS"

mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"

LOG="$LOG_DIR/V40_$(date +%Y%m%d_%H%M%S).log"

touch "$LOG"
chmod 600 "$LOG"

exec > >(tee -a "$LOG") 2>&1

echo "NASIFIXX LIVE DEPLOYMENT V40"

echo "Source: $SOURCE"
echo "Target: $TARGET"

test "$(whoami)" = "himelinc"
test -f "$SOURCE/artisan"
test -f "$SOURCE/public/index.php"

test -d "$TARGET"
test -f "$TARGET/artisan"
test ! -L "$TARGET"

command -v rsync >/dev/null

if [ "$(realpath "$SOURCE")" = "$(realpath "$TARGET")" ]; then
    echo "STOP: Source and target are identical."
    exit 1
fi

echo "===== BACKUP LIVE PROJECT ====="

BACKUP="$HOME/NFX_LIVE_BACKUPS/V40_$(date +%Y%m%d_%H%M%S)"

mkdir -p "$BACKUP"
chmod 700 "$BACKUP"

tar -czf "$BACKUP/project.tar.gz" \
    -C "$TARGET" .

chmod 600 "$BACKUP/project.tar.gz"

echo "===== SYNC PROJECT FILES ====="

rsync -a \
    --exclude='.git/' \
    --exclude='.env*' \
    --include='.env.example' \
    --exclude='storage/' \
    --exclude='vendor/' \
    --exclude='node_modules/' \
    --exclude='public/storage' \
    --exclude='public/uploads/' \
    --exclude='bootstrap/cache/' \
    --exclude='*.sql' \
    --exclude='error_log' \
    "$SOURCE/" "$TARGET/"

echo "===== VERIFY LIVE FILES ====="

test -f "$TARGET/public/index.php"
test -f "$TARGET/public/build/manifest.json"
test -f "$TARGET/public/nfx-test.html"

chmod 755 "$TARGET/public"
chmod 644 "$TARGET/public/index.php"
chmod 644 "$TARGET/public/.htaccess"

echo "===== RUN PRODUCTION SETUP ====="

/bin/bash "$TARGET/scripts/cpanel-deploy.sh"

echo "========================================"
echo " NASIFIXX LIVE SYNC COMPLETE"
echo "========================================"

echo "Backup: $BACKUP"
echo "Project: $TARGET"
echo "Document Root: $TARGET/public"
echo "Website: https://test.nasifixx.com"

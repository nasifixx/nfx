#!/usr/bin/env bash

set -Eeuo pipefail
umask 077

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

LOG_DIR="$HOME/NFX_DEPLOYMENT_LOGS"
mkdir -p "$LOG_DIR"

LOG="$LOG_DIR/nfx-deployment-$(date +%Y%m%d_%H%M%S).log"

exec > >(tee -a "$LOG") 2>&1

trap 'echo "DEPLOYMENT FAILED AT LINE $LINENO"' ERR

echo "========================================"
echo " NASIFIXX PRODUCTION DEPLOYMENT V24"
echo "========================================"

echo "Project: $ROOT"
echo "Account: $(whoami)"
echo "Server: $(hostname)"
echo "Log: $LOG"

test -f artisan
test -f composer.json
test -f composer.lock
test -f .env.example

echo "===== 1. PRODUCTION DIRECTORIES ====="

mkdir -p \
    storage/app/public \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    bootstrap/cache

chmod -R u+rwX storage bootstrap/cache

echo "===== 2. PHP SELECTION ====="

PHP=""

for BIN in \
    /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/cpanel/ea-php84/root/usr/bin/php \
    /usr/local/bin/php \
    /usr/bin/php
do
    if [ -x "$BIN" ] && "$BIN" -r '
        exit(
            PHP_VERSION_ID >= 80300 &&
            extension_loaded("pdo_mysql")
            ? 0 : 1
        );
    ' 2>/dev/null; then
        PHP="$BIN"
        break
    fi
done

if [ -z "$PHP" ]; then
    echo "ERROR: Compatible PHP not found."
    exit 1
fi

echo "Selected PHP: $PHP"

"$PHP" -v

echo "===== 3. COMPOSER DISCOVERY ====="

COMPOSER=""

for FILE in \
    /opt/cpanel/composer/bin/composer \
    /usr/local/bin/composer \
    /usr/bin/composer \
    "$HOME/composer.phar"
do
    if [ -f "$FILE" ]; then
        COMPOSER="$FILE"
        break
    fi
done

if [ -z "$COMPOSER" ]; then
    COMPOSER="$(command -v composer || true)"
fi

if [ -z "$COMPOSER" ]; then
    echo "ERROR: Composer not available."
    exit 1
fi

echo "Composer: $COMPOSER"

"$PHP" "$COMPOSER" --version

echo "===== 4. INSTALL DEPENDENCIES ====="

"$PHP" "$COMPOSER" install \
    --no-dev \
    --prefer-dist \
    --optimize-autoloader \
    --no-interaction \
    --no-scripts

test -f vendor/autoload.php

"$PHP" "$COMPOSER" check-platform-reqs --no-dev

echo "===== 5. PRODUCTION ENVIRONMENT ====="

if [ ! -f .env ]; then

    cp .env.example .env

    sed -i \
        -e 's/^APP_ENV=.*/APP_ENV=production/' \
        -e 's/^APP_DEBUG=.*/APP_DEBUG=false/' \
        -e 's|^APP_URL=.*|APP_URL=https://test.nasifixx.com|' \
        -e 's/^SESSION_DRIVER=.*/SESSION_DRIVER=file/' \
        -e 's/^CACHE_STORE=.*/CACHE_STORE=file/' \
        -e 's/^QUEUE_CONNECTION=.*/QUEUE_CONNECTION=sync/' \
        .env

    echo "Production ENV created."

else

    echo "Existing ENV preserved."

fi

chmod 600 .env

echo "===== 6. CLEAR CONFIG CACHE ====="

"$PHP" artisan config:clear

echo "===== 7. APPLICATION KEY ====="

if "$PHP" -r '
require "vendor/autoload.php";
$env = Dotenv\Dotenv::createImmutable(getcwd())->safeLoad();
exit(empty($env["APP_KEY"]) ? 0 : 1);
'; then
    "$PHP" artisan key:generate --force
else
    echo "Existing APP_KEY preserved."
fi

echo "===== 8. PACKAGE DISCOVERY ====="

"$PHP" artisan package:discover

echo "===== 9. CLEAR VIEW CACHE ====="

"$PHP" artisan view:clear
"$PHP" artisan route:clear

echo "===== 10. VERIFY PRODUCTION ASSETS ====="

test -s public/build/manifest.json

echo "Production assets: OK"

echo "===== 11. LARAVEL VERIFICATION ====="

"$PHP" artisan --version
"$PHP" -l public/index.php

echo "===== 12. REQUIRED FILES ====="

for FILE in \
    .env \
    vendor/autoload.php \
    public/index.php \
    public/build/manifest.json
do
    test -f "$FILE"
    echo "VERIFIED: $FILE"
done

echo "========================================"
echo " PRODUCTION DEPLOYMENT COMPLETE"
echo "========================================"

echo "Project: $ROOT"
echo "ENV: $ROOT/.env"
echo "Document Root: $ROOT/public"
echo "Deployment Log: $LOG"

echo "Database configuration must be verified separately."


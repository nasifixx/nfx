#!/usr/bin/env bash

set -Eeuo pipefail
umask 022

export XDEBUG_MODE=off

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

cd "$ROOT"

LOG_DIR="$HOME/NFX_DEPLOYMENT_LOGS"

mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"

LOG="$LOG_DIR/V27_$(date +%Y%m%d_%H%M%S).log"

touch "$LOG"
chmod 600 "$LOG"

exec > >(tee -a "$LOG") 2>&1

trap 'echo "ERROR: Deployment failed at line $LINENO"' ERR

echo "========================================"
echo " NASIFIXX SERVER DEPLOYMENT V27"
echo "========================================"

echo "Project: $ROOT"
echo "Account: $(whoami)"
echo "Hostname: $(hostname -f)"
echo "Log: $LOG"

test -f artisan
test -f composer.lock
test -f .env.example

echo "===== 1. PHP DISCOVERY ====="

PHP=""

for BIN in \
    /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/cpanel/ea-php84/root/usr/bin/php \
    /opt/alt/php85/usr/bin/php \
    /opt/alt/php84/usr/bin/php \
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
    echo "STOP: Compatible PHP with PDO MySQL not found."
    exit 1
fi

echo "Selected PHP: $PHP"
"$PHP" -v

echo "===== 2. FILE PERMISSIONS ====="

chmod 755 "$ROOT"
chmod 755 public
chmod 644 .htaccess
chmod 644 public/.htaccess
chmod 644 public/index.php
chmod 755 scripts/cpanel-deploy.sh

if [ -d public/build ]; then
    find public/build -type d -exec chmod 755 {} +
    find public/build -type f -exec chmod 644 {} +
fi

echo "===== 3. STORAGE DIRECTORIES ====="

mkdir -p \
    storage/app/public \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    bootstrap/cache

chmod -R u+rwX storage bootstrap/cache

echo "===== 4. COMPOSER DISCOVERY ====="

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
    echo "STOP: Composer is unavailable on hosting."
    exit 1
fi

"$PHP" "$COMPOSER" --version

echo "===== 5. INSTALL PRODUCTION DEPENDENCIES ====="

"$PHP" "$COMPOSER" install \
    --no-dev \
    --prefer-dist \
    --no-interaction \
    --optimize-autoloader \
    --no-scripts

test -s vendor/autoload.php

"$PHP" "$COMPOSER" check-platform-reqs --no-dev

echo "===== 6. ENV CONFIGURATION ====="

if [ ! -f .env ]; then

    (
        umask 077
        cp .env.example .env
    )

    chmod 600 .env

    sed -i \
        -e 's/^APP_ENV=.*/APP_ENV=production/' \
        -e 's/^APP_DEBUG=.*/APP_DEBUG=false/' \
        -e 's|^APP_URL=.*|APP_URL=https://test.nasifixx.com|' \
        -e 's/^SESSION_DRIVER=.*/SESSION_DRIVER=file/' \
        -e 's/^CACHE_STORE=.*/CACHE_STORE=file/' \
        -e 's/^QUEUE_CONNECTION=.*/QUEUE_CONNECTION=sync/' \
        .env

    echo "SUCCESS: Production ENV created."

else

    echo "Existing ENV preserved."

fi

chmod 600 .env

echo "===== 7. CLEAR STALE CONFIGURATION ====="

"$PHP" artisan config:clear

echo "===== 8. APPLICATION KEY ====="

if "$PHP" -r '
require "vendor/autoload.php";
$env = Dotenv\Dotenv::createImmutable(getcwd())->safeLoad();
exit(empty($env["APP_KEY"]) ? 0 : 1);
'; then

    "$PHP" artisan key:generate --force

else

    echo "Existing APP_KEY preserved."

fi

echo "===== 9. LARAVEL CACHE ====="

"$PHP" artisan package:discover
"$PHP" artisan config:clear
"$PHP" artisan route:clear
"$PHP" artisan view:clear

echo "===== 10. FRONTEND ASSETS ====="

test -s public/build/manifest.json

echo "Production Vite assets: OK"

echo "===== 11. APPLICATION VERIFICATION ====="

"$PHP" artisan --version
"$PHP" -l public/index.php

echo "===== 12. DATABASE CHECK ====="

"$PHP" <<'PHP_CODE'
<?php

require 'vendor/autoload.php';

$app = require 'bootstrap/app.php';

try {
    $app->make(
        Illuminate\Contracts\Console\Kernel::class
    )->bootstrap();

    echo "SUCCESS: Laravel application booted.\n";

    $driver = config('database.default');

    echo "Database Driver: $driver\n";

    if ($driver !== 'mysql') {
        echo "PENDING: Configure cPanel MySQL in .env.\n";
        exit(0);
    }

    try {
        Illuminate\Support\Facades\DB::connection()->getPdo();
        echo "SUCCESS: MySQL connected.\n";
    } catch (Throwable $e) {
        echo "PENDING: Database credentials or connection need verification.\n";
        echo "Error Code: " . $e->getCode() . "\n";
    }

} catch (Throwable $e) {
    echo "ERROR: Laravel application boot failed.\n";
    echo "Exception: " . get_class($e) . "\n";
    echo "Review the private Laravel error log.\n";
    exit(1);
}
PHP_CODE

echo "===== 13. FINAL FILE VERIFICATION ====="

for FILE in \
    .env \
    vendor/autoload.php \
    public/index.php \
    public/.htaccess \
    public/build/manifest.json
do
    test -f "$FILE"
    echo "VERIFIED: $FILE"
done

echo "========================================"
echo " SERVER SETUP V27 COMPLETED"
echo "========================================"

echo "Project: $ROOT"
echo "Document Root: $ROOT/public"
echo "ENV: $ROOT/.env"
echo "Log: $LOG"


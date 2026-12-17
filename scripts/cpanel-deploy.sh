#!/usr/bin/env bash

set -Eeuo pipefail
umask 022

export XDEBUG_MODE=off

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

cd "$ROOT"

LOG_DIR="$HOME/NFX_DEPLOYMENT_LOGS"

mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"

LOG="$LOG_DIR/V29_$(date +%Y%m%d_%H%M%S).log"

touch "$LOG"
chmod 600 "$LOG"

exec > >(tee -a "$LOG") 2>&1

trap 'echo "FAILED: Deployment stopped at line $LINENO"' ERR

echo "========================================"
echo " NASIFIXX SERVER RECOVERY V29"
echo "========================================"

echo "Account: $(whoami)"
echo "Server: $(hostname)"
echo "Project: $ROOT"
echo "Commit: $(git rev-parse --short HEAD 2>/dev/null || true)"

test -f artisan
test -f composer.lock
test -f .env.example

echo "===== 1. PHP AND COMPOSER DISCOVERY ====="

PHP=""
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
    echo "ERROR: Composer not available."
    exit 1
fi

for BIN in \
    /opt/cpanel/ea-php84/root/usr/bin/php \
    /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/alt/php84/usr/bin/php \
    /opt/alt/php85/usr/bin/php \
    /usr/local/bin/php \
    /usr/bin/php
do
    if [ -x "$BIN" ] &&
       "$BIN" -r '
           exit(
               PHP_VERSION_ID >= 80400 &&
               extension_loaded("pdo_mysql")
               ? 0 : 1
           );
       ' 2>/dev/null
    then
        if "$BIN" "$COMPOSER" \
            check-platform-reqs \
            --lock --no-dev >/dev/null 2>&1
        then
            PHP="$BIN"
            break
        fi
    fi
done

if [ -z "$PHP" ]; then
    echo "ERROR: No compatible PHP installation found."
    exit 1
fi

echo "PHP: $PHP"
echo "Composer: $COMPOSER"

"$PHP" -v

echo "===== 2. DIRECTORY PREPARATION ====="

mkdir -p \
    storage/app/public \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    bootstrap/cache

chmod -R u+rwX storage bootstrap/cache

chmod 755 public
chmod 644 public/index.php
chmod 644 public/.htaccess
chmod 644 .htaccess

if [ -d public/build ]; then
    find public/build -type d -exec chmod 755 {} +
    find public/build -type f -exec chmod 644 {} +
fi

echo "===== 3. COMPOSER INSTALLATION ====="

"$PHP" "$COMPOSER" install \
    --no-dev \
    --prefer-dist \
    --no-interaction \
    --optimize-autoloader \
    --no-scripts

test -s vendor/autoload.php

"$PHP" "$COMPOSER" \
    check-platform-reqs --no-dev

echo "===== 4. PRODUCTION ENVIRONMENT ====="

if [ ! -f .env ]; then

    (
        umask 077

        cp .env.example .env

        sed -i \
          -e 's/^APP_ENV=.*/APP_ENV=production/' \
          -e 's/^APP_DEBUG=.*/APP_DEBUG=false/' \
          -e 's|^APP_URL=.*|APP_URL=https://test.nasifixx.com|' \
          -e 's/^SESSION_DRIVER=.*/SESSION_DRIVER=file/' \
          -e 's/^CACHE_STORE=.*/CACHE_STORE=file/' \
          -e 's/^QUEUE_CONNECTION=.*/QUEUE_CONNECTION=sync/' \
          .env
    )

    echo "SUCCESS: ENV created."

else

    echo "Existing ENV preserved."

fi

chmod 600 .env

echo "===== 5. CLEAR STALE CONFIG CACHE ====="

"$PHP" artisan config:clear

echo "===== 6. APPLICATION KEY ====="

if "$PHP" -r '
require "vendor/autoload.php";
$env = Dotenv\Dotenv::createImmutable(getcwd())->safeLoad();
exit(empty($env["APP_KEY"]) ? 0 : 1);
'; then

    "$PHP" artisan key:generate --force

else

    echo "Existing APP_KEY preserved."

fi

echo "===== 7. LARAVEL RECOVERY ====="

"$PHP" artisan package:discover
"$PHP" artisan config:clear
"$PHP" artisan route:clear
"$PHP" artisan view:clear

echo "===== 8. APPLICATION BOOT TEST ====="

"$PHP" <<'PHP_CODE'
<?php

require 'vendor/autoload.php';

$app = require 'bootstrap/app.php';

try {
    $app->make(
        Illuminate\Contracts\Console\Kernel::class
    )->bootstrap();

    echo "SUCCESS: Laravel booted.\n";
    echo "Laravel: " . $app->version() . "\n";
    echo "PHP: " . PHP_VERSION . "\n";
    echo "APP_KEY: " .
        (config('app.key') ? 'CONFIGURED' : 'MISSING') . "\n";

    echo "Database Driver: " .
        config('database.default') . "\n";

    if (config('database.default') === 'mysql') {
        try {
            Illuminate\Support\Facades\DB::connection()->getPdo();
            echo "MySQL: CONNECTED\n";
        } catch (Throwable $e) {
            echo "MySQL: CONNECTION FAILED\n";
            echo "Database Error Code: " . $e->getCode() . "\n";
        }
    } else {
        echo "MySQL: NOT CONFIGURED\n";
    }

} catch (Throwable $e) {
    echo "BOOT FAILED\n";
    echo "Exception: " . get_class($e) . "\n";
    echo "Review private Laravel logs.\n";
    exit(1);
}
PHP_CODE

echo "===== 9. PRODUCTION FILE CHECK ====="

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

"$PHP" -l public/index.php

echo "===== 10. FINAL REPORT ====="

echo "Project: $ROOT"
echo "Required Document Root: $ROOT/public"
echo "Private Log: $LOG"

echo "========================================"
echo " SERVER RECOVERY V29 COMPLETED"
echo "========================================"


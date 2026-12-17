#!/usr/bin/env bash

set -Eeuo pipefail
umask 077

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "NASIFIXX CPANEL DEPLOYMENT"
echo "Project: $ROOT"

test -f artisan
test -f .env.example

if [ ! -f .env ]; then
    cp .env.example .env
    chmod 600 .env

    sed -i \
        -e 's/^APP_ENV=.*/APP_ENV=production/' \
        -e 's/^APP_DEBUG=.*/APP_DEBUG=false/' \
        .env

    echo "Production ENV created."
else
    echo "Existing ENV preserved."
fi

chmod 600 .env

PHP=""

for BIN in \
    /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/cpanel/ea-php84/root/usr/bin/php \
    /usr/local/bin/php
do
    if [ -x "$BIN" ] && \
       "$BIN" -r 'exit(PHP_VERSION_ID >= 80300 && extension_loaded("pdo_mysql") ? 0 : 1);'
    then
        PHP="$BIN"
        break
    fi
done

if [ -z "$PHP" ]; then
    echo "ERROR: Compatible PHP not found."
    exit 1
fi

"$PHP" -v

if [ ! -f vendor/autoload.php ]; then

    COMPOSER="$(command -v composer || true)"

    if [ -z "$COMPOSER" ]; then
        echo "ERROR: Composer unavailable."
        exit 1
    fi

    "$PHP" "$COMPOSER" install \
        --no-dev \
        --prefer-dist \
        --optimize-autoloader \
        --no-interaction \
        --no-scripts
fi

"$PHP" artisan config:clear

if "$PHP" -r '
require "vendor/autoload.php";
$env = Dotenv\Dotenv::createImmutable(getcwd())->safeLoad();
exit(empty($env["APP_KEY"]) ? 0 : 1);
'; then
    "$PHP" artisan key:generate --force
else
    echo "Existing APP_KEY preserved."
fi

mkdir -p \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    storage/app/public \
    bootstrap/cache

chmod -R u+rwX storage bootstrap/cache

"$PHP" artisan package:discover

echo "========================================"
echo " CPANEL ENV SETUP COMPLETE"
echo "========================================"

echo "ENV: $ROOT/.env"
echo "Document Root: $ROOT/public"
echo "Configure database credentials in ENV."

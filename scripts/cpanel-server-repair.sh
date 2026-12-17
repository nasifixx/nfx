#!/usr/bin/env bash

set -Eeuo pipefail
umask 077

ROOT="$HOME/test.nasifixx.com"
DOMAIN="https://test.nasifixx.com"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP="$HOME/NFX_SECURE_BACKUPS/V47_SERVER_$STAMP"

test "$(whoami)" = "himelinc"

mkdir -p "$BACKUP"
chmod 700 "$BACKUP"

LOG="$BACKUP/repair.log"

touch "$LOG"
chmod 600 "$LOG"

exec > >(tee -a "$LOG") 2>&1

trap 'echo "ERROR: Line $LINENO"' ERR

echo "===== HOSTING SERVER REPAIR V47 ====="

test -d "$ROOT"
cd "$ROOT"

test -f artisan
test -f public/index.php
test -f composer.json

echo "===== VERIFY DOCUMENT ROOT ====="

uapi --output=json DomainInfo single_domain_data \
    domain=test.nasifixx.com \
    > "$BACKUP/domain.json"

python3 - "$BACKUP/domain.json" "$ROOT/public" <<'PY'
import json
import os
import sys

data = json.load(open(sys.argv[1]))
result = data.get("result", {})
actual = (result.get("data") or {}).get("documentroot", "")

print("Actual:", actual)
print("Expected:", sys.argv[2])

if not result.get("status") or not actual:
    raise SystemExit("STOP: Domain information unavailable.")

if os.path.realpath(actual) != os.path.realpath(sys.argv[2]):
    raise SystemExit("STOP: Incorrect document root.")
PY

echo "===== BACKUP CONFIGURATION ====="

for FILE in .env .htaccess public/.htaccess
do
    if [ -f "$FILE" ]; then
        mkdir -p "$BACKUP/$(dirname "$FILE")"
        cp -p "$FILE" "$BACKUP/$FILE"
    fi
done

echo "===== REPAIR PUBLIC HTACCESS ====="

test ! -L public/.htaccess

cat > public/.htaccess <<'APACHE'
Options -Indexes
DirectoryIndex index.php

<IfModule mod_rewrite.c>
    RewriteEngine On

    RewriteRule "(^|/)\.(?!well-known(?:/|$))" - [F,L]

    RewriteCond %{HTTP:Authorization} .
    RewriteRule .* - [E=HTTP_AUTHORIZATION:%{HTTP:Authorization}]

    RewriteCond %{HTTP:x-xsrf-token} .
    RewriteRule .* - [E=HTTP_X_XSRF_TOKEN:%{HTTP:X-XSRF-Token}]

    RewriteCond %{REQUEST_FILENAME} !-d
    RewriteCond %{REQUEST_FILENAME} !-f
    RewriteRule ^ index.php [L]
</IfModule>

<FilesMatch "^(\.env.*|error_log|composer\.(json|lock))$">
    Require all denied
</FilesMatch>
APACHE

chmod 755 public
chmod 644 public/.htaccess public/index.php

echo "===== STATIC FILE TEST ====="

PROBE="$(mktemp "$ROOT/public/nfx-v47-XXXXXXXX.txt")"
BODY="$(mktemp)"

trap 'rm -f "$PROBE" "$BODY"' EXIT

printf 'NASIFIXX-V47-%s\n' "$STAMP" > "$PROBE"

chmod 644 "$PROBE"

HTTP="$(curl -sS \
    --connect-timeout 10 \
    --max-time 20 \
    -o "$BODY" \
    -w '%{http_code}' \
    "$DOMAIN/$(basename "$PROBE")?v=$STAMP")" || HTTP="000"

echo "Static HTTP: $HTTP"

if [ "$HTTP" != "200" ] || ! cmp -s "$PROBE" "$BODY"; then
    echo "STOP: Static files are not being served correctly."
    echo "Check parent HTACCESS, LiteSpeed and domain mapping."

    if [ -f "$BACKUP/public/.htaccess" ]; then
        cp -p "$BACKUP/public/.htaccess" public/.htaccess
    else
        rm -f public/.htaccess
    fi

    exit 1
fi

echo "Static file verification: SUCCESS"

echo "===== SELECT PHP ====="

PHP=""

for BIN in \
    /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/cpanel/ea-php84/root/usr/bin/php \
    /usr/local/bin/php \
    /usr/bin/php
do
    if [ -x "$BIN" ] && "$BIN" -r '
        exit(
            PHP_VERSION_ID >= 80400 &&
            extension_loaded("pdo_mysql") &&
            extension_loaded("mbstring") &&
            extension_loaded("openssl")
            ? 0 : 1
        );
    ' 2>/dev/null
    then
        PHP="$BIN"
        break
    fi
done

test -n "$PHP"

echo "PHP: $PHP"

"$PHP" -v

echo "===== PRODUCTION ENVIRONMENT ====="

test -f .env || {
    echo "STOP: Production ENV missing."
    exit 1
}

python3 <<'PY'
from pathlib import Path
import re

p = Path(".env")
s = p.read_text()

values = {
    "APP_ENV": "production",
    "APP_DEBUG": "false",
    "APP_URL": "https://test.nasifixx.com",
}

for key, value in values.items():
    pattern = rf"(?m)^[ \t]*{re.escape(key)}=.*$"

    if re.search(pattern, s):
        s = re.sub(pattern, lambda _: f"{key}={value}", s)
    else:
        s += f"\n{key}={value}\n"

p.write_text(s)
PY

chmod 600 .env

echo "===== COMPOSER ====="

COMPOSER=""

for BIN in \
    /opt/cpanel/composer/bin/composer \
    /usr/local/bin/composer \
    /usr/bin/composer \
    "$HOME/composer.phar"
do
    if [ -f "$BIN" ] &&
       "$PHP" "$BIN" --version >/dev/null 2>&1
    then
        COMPOSER="$BIN"
        break
    fi
done

test -n "$COMPOSER"

"$PHP" "$COMPOSER" install \
    --no-dev \
    --prefer-dist \
    --optimize-autoloader \
    --no-interaction \
    --no-scripts

"$PHP" "$COMPOSER" check-platform-reqs --no-dev

echo "===== STORAGE PERMISSIONS ====="

mkdir -p \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    bootstrap/cache

chmod 755 storage bootstrap/cache

echo "===== LARAVEL REPAIR ====="

test -f vendor/autoload.php

"$PHP" -r '
require "vendor/autoload.php";
$env = Dotenv\Dotenv::parse(file_get_contents(".env"));
exit(empty($env["APP_KEY"]) ? 1 : 0);
' || {
    echo "STOP: APP_KEY missing."
    exit 1
}

"$PHP" artisan package:discover
"$PHP" artisan config:clear
"$PHP" artisan route:clear
"$PHP" artisan view:clear
"$PHP" artisan --version

echo "===== MYSQL CONNECTION ====="

"$PHP" <<'PHP_CHECK'
<?php

require 'vendor/autoload.php';

$app = require 'bootstrap/app.php';

$app->make(
    Illuminate\Contracts\Console\Kernel::class
)->bootstrap();

try {
    Illuminate\Support\Facades\DB::connection()->getPdo();

    echo "MYSQL CONNECTION: SUCCESS\n";
} catch (Throwable $e) {
    echo "MYSQL CONNECTION: FAILED\n";
    exit(1);
}
PHP_CHECK

echo "===== VITE ASSETS ====="

test -f public/build/manifest.json

echo "===== LIVE WEBSITE TEST ====="

HTTP="$(curl -sS \
    --connect-timeout 10 \
    --max-time 20 \
    -o "$BODY" \
    -w '%{http_code}' \
    "$DOMAIN/?v=$STAMP")" || HTTP="000"

echo "Homepage HTTP: $HTTP"

if [ "$HTTP" = "200" ] &&
   ! grep -qi 'Index of /' "$BODY"
then
    echo "BASIC LIVE VERIFICATION: SUCCESS"
else
    echo "LIVE WEBSITE: FAILED"
    exit 1
fi

echo "===== V47 REPAIR COMPLETE ====="
echo "Backup: $BACKUP"
echo "Log: $LOG"


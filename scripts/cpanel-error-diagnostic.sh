#!/usr/bin/env bash

set -u
umask 077

ROOT="$HOME/test.nasifixx.com"
DOMAIN="https://test.nasifixx.com"
REPORT="$HOME/NFX_ERROR_REPORT_V48.txt"

touch "$REPORT"
chmod 600 "$REPORT"

exec > "$REPORT" 2>&1

echo "========================================"
echo " NASIFIXX SERVER ERROR REPORT V48"
echo "========================================"

date
whoami
hostname

echo "===== 1. DOMAIN CONFIGURATION ====="

if command -v uapi >/dev/null 2>&1; then
    uapi --output=json DomainInfo single_domain_data \
        domain=test.nasifixx.com
else
    echo "UAPI unavailable."
fi

echo "===== 2. PROJECT LOCATIONS ====="

for DIR in \
    "$ROOT" \
    "$HOME/repositories/nfx" \
    "$HOME/repositories/nfx-live" \
    "$HOME/test.himelin.com"
do
    echo
    echo "Checking: $DIR"

    if [ -d "$DIR" ]; then
        ls -ld "$DIR"

        for FILE in \
            artisan \
            composer.json \
            composer.lock \
            .env \
            .htaccess \
            vendor/autoload.php \
            public/index.php \
            public/.htaccess \
            public/build/manifest.json \
            public/nfx-test.html
        do
            if [ -f "$DIR/$FILE" ]; then
                echo "FOUND: $FILE"
            else
                echo "MISSING: $FILE"
            fi
        done
    else
        echo "DIRECTORY MISSING"
    fi
done

echo "===== 3. PHP VERSION AND EXTENSIONS ====="

for PHP in \
    /opt/cpanel/ea-php85/root/usr/bin/php \
    /opt/cpanel/ea-php84/root/usr/bin/php \
    /usr/local/bin/php \
    /usr/bin/php
do
    if [ -x "$PHP" ]; then
        echo
        echo "PHP Binary: $PHP"
        "$PHP" -v
        "$PHP" -m
    fi
done

echo "===== 4. LIVE HTTP STATUS ====="

for PAGE in \
    "/" \
    "/index.php" \
    "/robots.txt" \
    "/nfx-test.html" \
    "/build/manifest.json"
do
    printf '%-35s' "$PAGE"

    curl -sS \
        --connect-timeout 10 \
        --max-time 15 \
        -o /dev/null \
        -w "HTTP %{http_code}\n" \
        "$DOMAIN$PAGE?v=$(date +%s)" || true
done

echo "===== 5. HTACCESS CONFIGURATION ====="

for FILE in \
    "$ROOT/.htaccess" \
    "$ROOT/public/.htaccess"
do
    echo
    echo "File: $FILE"

    if [ -f "$FILE" ]; then
        ls -l "$FILE"
        sed -n '1,150p' "$FILE"
    else
        echo "MISSING"
    fi
done

echo "===== 6. SERVER ERROR LOGS ====="

for FILE in \
    "$ROOT/error_log" \
    "$ROOT/public/error_log" \
    "$ROOT/storage/logs/laravel.log"
do
    echo
    echo "Log: $FILE"

    if [ -f "$FILE" ]; then
        tail -n 60 "$FILE"
    else
        echo "LOG NOT FOUND"
    fi
done

echo "===== 7. ADDITIONAL ERROR LOGS ====="

for DIR in "$ROOT/storage/logs" "$HOME/logs"
do
    if [ -d "$DIR" ]; then
        find "$DIR" -maxdepth 2 -type f \
            \( -name 'laravel-*.log' \
            -o -name 'error_log' \
            -o -name '*error*log' \) \
            -mtime -7 -print 2>/dev/null
    fi
done

echo "===== 8. V47 DEPLOYMENT LOG ====="

if [ -d "$HOME/NFX_SECURE_BACKUPS" ]; then
    LATEST="$(find "$HOME/NFX_SECURE_BACKUPS" \
        -maxdepth 2 \
        -type f \
        -path '*/V47_SERVER_*/repair.log' \
        -print 2>/dev/null | sort | tail -n 1)"

    if [ -n "$LATEST" ]; then
        echo "Log: $LATEST"
        tail -n 80 "$LATEST"
    else
        echo "V47 SERVER REPAIR LOG NOT FOUND"
    fi
fi

echo "===== 9. LARAVEL BOOT TEST ====="

if [ -f "$ROOT/artisan" ] &&
   [ -f "$ROOT/vendor/autoload.php" ] &&
   [ -f "$ROOT/.env" ]
then
    cd "$ROOT"

    PHP=""

    for BIN in \
        /opt/cpanel/ea-php85/root/usr/bin/php \
        /opt/cpanel/ea-php84/root/usr/bin/php \
        /usr/local/bin/php
    do
        if [ -x "$BIN" ] &&
           "$BIN" -r 'exit(PHP_VERSION_ID >= 80400 ? 0 : 1);'
        then
            PHP="$BIN"
            break
        fi
    done

    if [ -n "$PHP" ]; then
        "$PHP" -l public/index.php
        APP_DEBUG=false "$PHP" artisan --version
    else
        echo "Compatible PHP not found."
    fi
else
    echo "BOOT TEST SKIPPED: Required files missing."
fi

echo "========================================"
echo " SERVER DIAGNOSTIC COMPLETE"
echo "========================================"
echo "Report: $REPORT"


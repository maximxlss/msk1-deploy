#!/bin/sh

# vibecoded

# Issues/renews one cert per domain independently so a domain whose DNS
# isn't pointed at us yet (e.g. photos.goonersolutions.com) can't block
# issuance for the others, and retries back off exponentially instead of
# hammering Let's Encrypt every 10s forever.
set -u

CERTBOT_COMMON="--webroot -w /var/www/certbot --email maximxlssoff@gmail.com --agree-tos --non-interactive"
LOCK_DIR=/var/www/certbot/.certbot.lock
INITIAL_BACKOFF=10
MAX_BACKOFF=21600 # 6h

# Simple mkdir-based mutex (portable, no flock needed) so the parallel
# per-domain loops don't step on certbot's own config-directory lock.
with_lock() {
    while ! mkdir "$LOCK_DIR" 2>/dev/null; do
        sleep 1
    done
    "$@"
    rc=$?
    rmdir "$LOCK_DIR"
    return $rc
}

issue_and_renew() {
    domain="$1"
    backoff=$INITIAL_BACKOFF

    until with_lock certbot certonly $CERTBOT_COMMON -d "$domain"; do
        echo "[$domain] issuance failed, retrying in ${backoff}s"
        sleep "$backoff" & wait
        backoff=$((backoff * 2))
        [ "$backoff" -gt "$MAX_BACKOFF" ] && backoff=$MAX_BACKOFF
    done
    echo "[$domain] certificate issued"

    while :; do
        # no curl/wget in the certbot image; use the bundled python3 instead
        with_lock certbot renew $CERTBOT_COMMON --cert-name "$domain" \
            --deploy-hook "python3 -c \"import urllib.request; urllib.request.urlopen('http://nginx/nginx-clear-cache', timeout=5)\""
        sleep 12h & wait
    done
}

trap 'kill 0' TERM INT

issue_and_renew tv.xls.msk.ru &
issue_and_renew moq.tv.xls.msk.ru &
issue_and_renew photos.goonersolutions.com &
issue_and_renew vikunja.xls.msk.ru &

wait

#!/bin/sh
# Put Living Cape Cod and the Islands beside Living Bay Area on the Bay Area's Oracle server, under its own DuckDNS name.
#   sh cities/cape-cod/deploy-oracle.sh SERVER_IP NAME.duckdns.org
# The Bay Area must be deployed there first: its Caddy holds ports 80 and 443 and serves this city too
# (deploy/compose.shared.yaml). Before the first run, point the DuckDNS name at SERVER_IP. Later updates: commit, run again.
set -e
IP=$1; SITE=$2
[ -n "$IP" ] && [ -n "$SITE" ] || { sed -n '2,5p' "$0"; exit 1; }
cd "$(dirname "$0")/../.."
H=ubuntu@$IP; D=/opt/living-cape-cod; P=8788
. cities/cape-cod/tiles.env
[ -s "release/$CITY_FILE" ] || { echo "release/$CITY_FILE is missing: pack the tiles first"; exit 1; }
ssh "$H" 'docker network inspect living-web >/dev/null 2>&1 && [ -d /opt/living-sites ] && cd /opt/living-bay-area && docker compose ps -q caddy | grep -q .' \
  || { echo "the Bay Area's shared Caddy is not running on $IP: deploy the Bay Area there first"; exit 1; }
ssh "$H" "[ -d $D ] || { sudo mkdir -p $D && sudo chown \$(id -u):\$(id -g) $D; }"

# The server's settings. push.sh copies .env from here, so the local one is set aside and put back afterward.
[ ! -f .env ] || cp .env .env.local-backup
trap '[ -f .env.local-backup ] && mv .env.local-backup .env' EXIT
cat > .env <<EOT
CITY=cape-cod
COMPOSE_PROJECT_NAME=living-cape-cod
PUBLIC_URL=https://$SITE
SITE=$SITE
TRUST_PROXY=proxy
APP_PORT=$P
COMPOSE_FILE=compose.yaml:deploy/compose.shared.yaml
EOT
[ ! -f .env.local-backup ] || grep -E '^API_[A-Z0-9_]+=' .env.local-backup >> .env || true
CITY=cape-cod DIR=$D sh deploy/push.sh "$H" none

# Hand the name to the Bay Area's Caddy, which gets its certificate on the first visit.
printf '%s {\n\treverse_proxy living-cape-cod:8787 {\n\t\tflush_interval -1\n\t}\n}\n' "$SITE" | ssh "$H" 'cat > /opt/living-sites/cape-cod.caddy'
ssh "$H" 'cd /opt/living-bay-area && docker compose exec -T caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile'

echo "checking https://$SITE"
for i in 1 2 3 4 5 6; do curl -fsS "https://$SITE/api/health" && echo && break; sleep 5; done

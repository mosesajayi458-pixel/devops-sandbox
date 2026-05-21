#!/bin/bash
set -e

NAME=$1
TTL=${2:-1800}

ENV_ID="env-$(date +%s%N | tail -c 8)"
NETWORK="net-$ENV_ID"

if [ -z "$NAME" ]; then
  echo "Usage: ./create_env.sh <name> [ttl_seconds]"
  exit 1
fi

# Detect runtime paths
if [ -d "/envs" ] && [ -d "/logs" ]; then
  ENVS_DIR="/envs"
  LOGS_DIR="/logs"
  NGINX_CONF_DIR="/nginx-conf"
else
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  ROOT_DIR="$(dirname "$SCRIPT_DIR")"

  ENVS_DIR="$ROOT_DIR/envs"
  LOGS_DIR="$ROOT_DIR/logs"
  NGINX_CONF_DIR="$ROOT_DIR/nginx/conf.d"
fi

echo "Creating environment $ENV_ID..."

mkdir -p "$ENVS_DIR"
mkdir -p "$LOGS_DIR/$ENV_ID"
mkdir -p "$NGINX_CONF_DIR"

# Permanent permissions fix
chmod -R 777 "$ENVS_DIR"
chmod -R 777 "$LOGS_DIR"

docker network create "$NETWORK"

docker network connect "$NETWORK" sandbox-nginx || true

CONTAINER_ID=$(docker run -d \
  --network "$NETWORK" \
  --label sandbox.env="$ENV_ID" \
  -e ENV_ID="$ENV_ID" \
  --name "app-$ENV_ID" \
  devops-sandbox-app)

CREATED_AT=$(date +%s)

APP_IP=$(docker inspect -f '{{range.NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "app-$ENV_ID")

# Stream logs
docker logs -f "$CONTAINER_ID" > "$LOGS_DIR/$ENV_ID/app.log" 2>&1 &
LOG_PID=$!

TMP_FILE="$ENVS_DIR/$ENV_ID.tmp"
STATE_FILE="$ENVS_DIR/$ENV_ID.json"

cat > "$TMP_FILE" <<EOF
{
  "id": "$ENV_ID",
  "name": "$NAME",
  "created_at": $CREATED_AT,
  "ttl": $TTL,
  "status": "running",
  "container_id": "$CONTAINER_ID",
  "network": "$NETWORK",
  "log_pid": $LOG_PID,
  "app_ip": "$APP_IP"
}
EOF

mv "$TMP_FILE" "$STATE_FILE"

# Ensure state file is writable
chmod 666 "$STATE_FILE"

# Ensure log dir writable
chmod -R 777 "$LOGS_DIR/$ENV_ID"

cat > "$NGINX_CONF_DIR/$ENV_ID.conf" <<EOF
server {
    listen 80;
    server_name $ENV_ID.local;

    location / {
        proxy_pass http://$APP_IP:5000;
    }
}
EOF

docker exec sandbox-nginx nginx -s reload

echo "Environment created successfully!"
echo "ENV_ID: $ENV_ID"
echo "URL: http://$ENV_ID.local"
echo "TTL: $TTL seconds"
echo "App IP: $APP_IP"
echo "Logs: $LOGS_DIR/$ENV_ID/app.log"

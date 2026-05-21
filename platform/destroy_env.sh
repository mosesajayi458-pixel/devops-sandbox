#!/bin/bash

set -e

ENV_ID=$1

if [ -z "$ENV_ID" ]; then
  echo "Usage: ./destroy_env.sh <env_id>"
  exit 1
fi

# Get project root directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

ENVS_DIR="$ROOT_DIR/envs"
LOGS_DIR="$ROOT_DIR/logs"
NGINX_CONF_DIR="$ROOT_DIR/nginx/conf.d"

STATE_FILE="$ENVS_DIR/$ENV_ID.json"

if [ ! -f "$STATE_FILE" ]; then
  echo "No state file found for $ENV_ID"
  exit 1
fi

CONTAINER_ID=$(jq -r '.container_id' "$STATE_FILE")
NETWORK=$(jq -r '.network' "$STATE_FILE")
LOG_PID=$(jq -r '.log_pid' "$STATE_FILE")

echo "Destroying $ENV_ID..."

# Kill log shipping process
if [ "$LOG_PID" != "null" ] && [ -n "$LOG_PID" ]; then
  kill "$LOG_PID" 2>/dev/null || true
  echo "Killed log shipper process PID=$LOG_PID"
fi

# Archive logs
mkdir -p "$LOGS_DIR/archived/$ENV_ID"
if [ -d "$LOGS_DIR/$ENV_ID" ]; then
  cp -r "$LOGS_DIR/$ENV_ID/"* "$LOGS_DIR/archived/$ENV_ID/" 2>/dev/null || true
fi

# Remove container
docker rm -f "$CONTAINER_ID" 2>/dev/null || true

# Disconnect nginx from env network
docker network disconnect "$NETWORK" sandbox-nginx 2>/dev/null || true

# Remove network
docker network rm "$NETWORK" 2>/dev/null || true

# Remove nginx config and reload nginx
rm -f "$NGINX_CONF_DIR/$ENV_ID.conf"
docker exec sandbox-nginx nginx -s reload

# Remove env logs folder
rm -rf "$LOGS_DIR/$ENV_ID"

# Remove state file
rm -f "$STATE_FILE"

echo "$ENV_ID destroyed successfully."

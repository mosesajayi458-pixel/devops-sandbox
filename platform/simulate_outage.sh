#!/bin/bash

ENV_ID=""
MODE=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --env) ENV_ID="$2"; shift 2 ;;
    --mode) MODE="$2"; shift 2 ;;
    *) shift ;;
  esac
done

if [ -z "$ENV_ID" ] || [ -z "$MODE" ]; then
  echo "Usage: ./simulate_outage.sh --env <env_id> --mode <crash|pause|network|recover>"
  exit 1
fi

if [[ "$ENV_ID" == "sandbox-nginx" || "$ENV_ID" == "sandbox-api" ]]; then
  echo "Refusing to simulate outage on core services."
  exit 1
fi

STATE_FILE="envs/$ENV_ID.json"
CONTAINER_ID=$(jq -r '.container_id' $STATE_FILE)
NETWORK=$(jq -r '.network' $STATE_FILE)

case $MODE in
  crash)
    docker kill $CONTAINER_ID
    ;;
  pause)
    docker pause $CONTAINER_ID
    ;;
  network)
    docker network disconnect $NETWORK $CONTAINER_ID
    ;;
  recover)
    docker unpause $CONTAINER_ID 2>/dev/null
    docker network connect $NETWORK $CONTAINER_ID 2>/dev/null
    docker start $CONTAINER_ID 2>/dev/null
    ;;
  *)
    echo "Unknown mode: $MODE"
    exit 1
    ;;
esac

echo "Simulation done: $MODE on $ENV_ID"

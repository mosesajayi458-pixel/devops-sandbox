#!/bin/bash

LOGFILE="logs/cleanup.log"

mkdir -p logs

while true; do
  for file in envs/*.json; do
    [ -e "$file" ] || continue

    ENV_ID=$(jq -r '.id' $file)
    CREATED_AT=$(jq -r '.created_at' $file)
    TTL=$(jq -r '.ttl' $file)

    NOW=$(date +%s)
    EXPIRE=$((CREATED_AT + TTL))

    if [ $NOW -gt $EXPIRE ]; then
      echo "$(date) Expired: $ENV_ID destroying..." >> $LOGFILE
      ./platform/destroy_env.sh $ENV_ID >> $LOGFILE 2>&1
    fi
  done

  sleep 60
done

#!/usr/bin/env bash
set -euo pipefail

CONTAINER="${1:?Usage: wait-for-cql.sh <container-name> [timeout-seconds]}"
TIMEOUT="${2:-120}"

echo "Waiting for CQL on $CONTAINER (timeout: ${TIMEOUT}s)..."
elapsed=0
while [ "$elapsed" -lt "$TIMEOUT" ]; do
    if docker exec "$CONTAINER" cqlsh -e "DESCRIBE KEYSPACES" >/dev/null 2>&1; then
        echo "$CONTAINER is ready (${elapsed}s)."
        exit 0
    fi
    sleep 2
    elapsed=$((elapsed + 2))
done

echo "ERROR: $CONTAINER not ready after ${TIMEOUT}s"
exit 1

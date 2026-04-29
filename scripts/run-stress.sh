#!/usr/bin/env bash
set -euo pipefail

TARGET="${1:?Usage: run-stress.sh <target: scylla-demo|cassandra-demo> <write|mixed> [n-operations]}"
WORKLOAD="${2:?Usage: run-stress.sh <target: scylla-demo|cassandra-demo> <write|mixed> [n-operations]}"
N_OPS="${3:-1000000}"
THREADS="${4:-200}"

STRESS_BIN="/opt/cassandra/tools/bin/cassandra-stress"
MODE_OPTS="-mode native cql3 protocolVersion=4 maxPending=256 connectionsPerHost=4"
COL_OPTS="-col n=FIXED\(10\) size=FIXED\(256\)"

case "$WORKLOAD" in
    write)
        CMD="$STRESS_BIN write n=$N_OPS cl=ONE $COL_OPTS -rate threads=$THREADS -node $TARGET $MODE_OPTS"
        ;;
    mixed)
        CMD="$STRESS_BIN mixed ratio\(write=1,read=3\) n=$N_OPS cl=ONE $COL_OPTS -rate threads=$THREADS -node $TARGET $MODE_OPTS"
        ;;
    *)
        echo "Unknown workload: $WORKLOAD (expected 'write' or 'mixed')"
        exit 1
        ;;
esac

echo "=== Running $WORKLOAD stress on $TARGET ($N_OPS ops, $THREADS threads) ==="
echo ""

docker exec stress-runner bash -c "$CMD" 2>&1

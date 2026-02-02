#!/bin/bash

TRIES=3
QUERY_NUM=1

if [ -z "${ALTINITY_HOST:-}" ]; then
    echo "ALTINITY_HOST is required" >&2
    exit 1
fi
if [ -z "${ALTINITY_PASSWORD:-}" ]; then
    echo "ALTINITY_PASSWORD is required" >&2
    exit 1
fi

ALTINITY_PORT=${ALTINITY_PORT:-9440}
ALTINITY_USER=${ALTINITY_USER:-admin}
ALTINITY_SECURE=${ALTINITY_SECURE:-1}

SECURE_ARGS=()
if [ "$ALTINITY_SECURE" = "1" ]; then
    SECURE_ARGS+=(--secure)
fi

OBJECT_STORAGE_ARGS=()
if [ -n "${OBJECT_STORAGE_CLUSTER:-}" ]; then
    OBJECT_STORAGE_ARGS+=(--object_storage_cluster="${OBJECT_STORAGE_CLUSTER}")
fi

cat queries.sql | while read -r query; do
    echo -n "["
    for i in $(seq 1 $TRIES); do
        RES=$(clickhouse-client \
            --host "$ALTINITY_HOST" \
            --port "$ALTINITY_PORT" \
            --user "$ALTINITY_USER" \
            --password "$ALTINITY_PASSWORD" \
            "${SECURE_ARGS[@]}" \
            "${OBJECT_STORAGE_ARGS[@]}" \
            --time --format Null --query="$query" --progress 0 ${EXTRA_SETTINGS:-} 2>&1)
        STATUS=$?
        if [ "$STATUS" = "0" ]; then
            echo -n "${RES}"
        else
            echo -n "null"
        fi
        [[ "$i" != $TRIES ]] && echo -n ", "

        echo "${QUERY_NUM},${i},${RES}" >> result.csv
    done
    echo "],"

    # --format=Null is client-side formatting. The query result is still sent back to the client.

    QUERY_NUM=$((QUERY_NUM + 1))
done

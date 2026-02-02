#!/bin/bash -e

if [ -z "${ALTINITY_HOST:-}" ]; then
    echo "ALTINITY_HOST is required" >&2
    exit 1
fi
if [ -z "${ALTINITY_PASSWORD:-}" ]; then
    echo "ALTINITY_PASSWORD is required" >&2
    exit 1
fi

if [ -z "${ICEBERG_TABLE_S3_PATH:-}" ]; then
    echo "ICEBERG_TABLE_S3_PATH is required" >&2
    exit 1
fi
if [ -z "${ICEBERG_WAREHOUSE:-}" ]; then
    echo "ICEBERG_WAREHOUSE is required" >&2
    exit 1
fi
if [ -z "${ICEBERG_REST_URL:-}" ]; then
    echo "ICEBERG_REST_URL is required" >&2
    exit 1
fi
if [ -z "${ICEBERG_AUTH_HEADER:-}" ]; then
    echo "ICEBERG_AUTH_HEADER is required" >&2
    exit 1
fi

ALTINITY_PORT=${ALTINITY_PORT:-9440}
ALTINITY_USER=${ALTINITY_USER:-admin}
ALTINITY_SECURE=${ALTINITY_SECURE:-1}
ICEBERG_REGION=${ICEBERG_REGION:-us-east-1}

SECURE_ARGS=()
if [ "$ALTINITY_SECURE" = "1" ]; then
    SECURE_ARGS+=(--secure)
fi

render_create_sql() {
    python3 - <<'PY'
import os, sys
path = os.path.join(os.getcwd(), 'create.sql')
with open(path, 'r') as f:
    data = f.read()
values = {
    'ICEBERG_TABLE_S3_PATH': os.environ.get('ICEBERG_TABLE_S3_PATH', ''),
    'ICEBERG_WAREHOUSE': os.environ.get('ICEBERG_WAREHOUSE', ''),
    'ICEBERG_REST_URL': os.environ.get('ICEBERG_REST_URL', ''),
    'ICEBERG_AUTH_HEADER': os.environ.get('ICEBERG_AUTH_HEADER', ''),
    'ICEBERG_REGION': os.environ.get('ICEBERG_REGION', 'us-east-1'),
}
missing = [k for k, v in values.items() if not v]
if missing:
    sys.stderr.write('Missing env vars: ' + ', '.join(missing) + '\n')
    sys.exit(1)
for key, value in values.items():
    data = data.replace(f'__{key}__', value)
sys.stdout.write(data)
PY
}

CREATE_SQL=$(mktemp)
render_create_sql > "$CREATE_SQL"
clickhouse-client \
    --host "$ALTINITY_HOST" \
    --port "$ALTINITY_PORT" \
    --user "$ALTINITY_USER" \
    --password "$ALTINITY_PASSWORD" \
    "${SECURE_ARGS[@]}" \
    --multiquery < "$CREATE_SQL"

rm -f "$CREATE_SQL"

if [ "${SKIP_LOAD:-0}" != "1" ]; then
    LOAD_SQL=$(mktemp)
    {
        echo "SET write_full_path_in_iceberg_metadata=1;"
        echo "SET allow_experimental_insert_into_iceberg=1;"
        echo "SET remote_filesystem_read_prefetch=0, input_format_parquet_memory_high_watermark=429496729, max_threads=1, max_insert_threads=1;"
        for i in $(seq 0 99); do
            echo "INSERT INTO ice_direct.\`clickbench.hits5\` SELECT * FROM s3('https://clickhouse-public-datasets.s3.eu-central-1.amazonaws.com/hits_compatible/athena_partitioned/hits_${i}.parquet',NOSIGN) ORDER BY CounterID, EventDate, UserID, EventTime, WatchID;"
        done
    } > "$LOAD_SQL"

    SECONDS=0
    clickhouse-client \
        --host "$ALTINITY_HOST" \
        --port "$ALTINITY_PORT" \
        --user "$ALTINITY_USER" \
        --password "$ALTINITY_PASSWORD" \
        "${SECURE_ARGS[@]}" \
        --multiquery --queries-file "$LOAD_SQL"
    LOAD_TIME_SECONDS=${LOAD_TIME_SECONDS:-$SECONDS}

    rm -f "$LOAD_SQL"
else
    LOAD_TIME_SECONDS=${LOAD_TIME_SECONDS:-0}
fi

./run.sh

echo "Load time: ${LOAD_TIME_SECONDS:-0}"
echo "Data size: ${DATA_SIZE_BYTES:-0}"

# Altinity ☁️ (aws, iceberg, antalya)

This scenario benchmarks ClickBench queries against an Iceberg table stored on S3 and queried by Altinity.Cloud with optional AntaLya swarm acceleration for object storage reads. The setup follows standard ClickBench practices and mirrors the official Altinity Cloud + AntaLya workflow.

## Scenario summary

| Component | Demo-friendly name | Purpose |
| --- | --- | --- |
| Main ClickHouse cluster | `demo-main` | Executes queries and manages the Iceberg table definition. |
| Swarm cluster | `swarm-demo` | Optional object storage compute acceleration via `--object_storage_cluster`. |
| Data lake | `lake-demo` | Iceberg warehouse backed by S3. |
| Iceberg catalog | `ice_direct` | Catalog name used in SQL (`ice_direct.\`clickbench.hits5\``). |

Tested version: `25.8.14.20001.altinityantalya`.

## Reference docs

- Altinity.Cloud cluster quickstart: https://docs.altinity.com/altinitycloud/quickstartguide/clusterfirsttime/
- AntaLya swarms: https://docs.altinity.com/altinityantalya/antalya-quick-start-guide/working-with-swarms/
- AntaLya data lakes: https://docs.altinity.com/altinityantalya/antalya-quick-start-guide/working-with-data-lakes/

## Hardware and cost (preserved)

### Main cluster (Altinity.Cloud)

| Item | Value |
| --- | --- |
| Instance type | `m6i.large` (2 CPU, 7 GB RAM) |
| Disk | 20 GB gp3 (125 MB/s), used only for cache/temp |
| Est. monthly cost (instance) | $255.58 |
| Est. monthly cost (disk) | $255.58 |
| Environment | `aws-us-west-2` |

### Swarm cluster (AntaLya)

| Item | Value |
| --- | --- |
| Instance type | `c7g.2xlarge` spot (8 CPU, 14 GB RAM) |
| Disk | 50 GB gp3 |
| Est. monthly cost (instance) | $365.48 |
| Est. monthly cost (disk) | $667.16 |

### Swarm scaling scenarios used in results

| Result file | Swarm nodes | Instance type | Est. monthly cost |
| --- | --- | --- | --- |
| `results/no-swarm.m6i.large.json` | none | n/a | n/a |
| `results/no-swarm.c6a.4xlarge.json` | none | `c6a.4xlarge` | $538.22 |
| `results/swarm-c7g.2xlarge-1x.json` | 1 | `c7g.2xlarge` spot | $365.48 |
| `results/swarm-m7g.large-1x.json` | 1 | `m7g.large` spot | $200.43 |
| `results/swarm-m7g.large-5x.json` | 5 | `m7g.large` spot | $1002.14 |
| `results/swarm-c7g.2xlarge-2x.json` | 2 | `c7g.2xlarge` spot | $730.96 |
| `results/swarm-c6a.4xlarge-2x.json` | 2 | main: `c6a.4xlarge`, swarm: `c6a.4xlarge` | $538.22 + $1076.44 |
| `results/swarm-c7g.2xlarge-main-1x.json` | 1 | main: `c7g.2xlarge`, swarm: `c7g.2xlarge` | $283.20 + $365.48 |
| `results/swarm-c7g.2xlarge-main-2x.json` | 2 | main: `c7g.2xlarge`, swarm: `c7g.2xlarge` | $283.20 + $730.96 |

## Demo-friendly endpoints and names

These are sanitized examples that keep the same structure as the real endpoints.

| Item | Example |
| --- | --- |
| Main cluster host | `demo-clickbench.aws-us-west-2.dev.altinity.cloud` |
| Main cluster port | `9440` |
| Main cluster user | `admin` |
| Swarm cluster name | `swarm-demo` |
| Iceberg REST catalog URL | `http://ice-rest-catalog:5000` |
| Iceberg warehouse | `s3://aws-demo-iceberg` |
| Iceberg table path | `s3://aws-demo-iceberg/clickbench/hits5/` |
| Iceberg region | `us-east-1` |

## Prerequisites and setup

1) Create the main Altinity.Cloud cluster

- Follow the Altinity.Cloud quickstart guide.
- Use the instance type and disk configuration from the tables above.
- Record the host, port, and credentials for `clickhouse-client`.

2) Create the AntaLya swarm cluster

- Follow the AntaLya swarm guide.
- Use the instance type and disk configuration from the tables above.
- Name the swarm cluster (example: `swarm-demo`).

3) Create the AntaLya data lake

- Follow the AntaLya data lake guide.
- Record the Iceberg REST catalog URL and credentials.

4) Configure the data lake in the main cluster

- Create an Iceberg catalog named `ice_direct` in the main cluster.
- The table DDL in `create.sql` assumes `ice_direct` is already configured.

5) Enable swarm for the main cluster

- Enable object storage swarm access in the main cluster.
- Use the swarm name when running queries via `--object_storage_cluster`.

## Environment variables (required and optional)

| Variable | Required | Description |
| --- | --- | --- |
| `ALTINITY_HOST` | yes | Main cluster host (e.g., `demo-clickbench.aws-us-west-2.dev.altinity.cloud`). |
| `ALTINITY_PORT` | no | Main cluster port (default `9440`). |
| `ALTINITY_USER` | no | Main cluster user (default `admin`). |
| `ALTINITY_PASSWORD` | yes | Main cluster password (store in a secret manager). |
| `ALTINITY_SECURE` | no | Use TLS if `1` (default `1`). |
| `ICEBERG_TABLE_S3_PATH` | yes | Iceberg table path (e.g., `s3://aws-demo-iceberg/clickbench/hits5/`). |
| `ICEBERG_WAREHOUSE` | yes | Iceberg warehouse path (e.g., `s3://aws-demo-iceberg`). |
| `ICEBERG_REST_URL` | yes | Iceberg REST catalog URL (e.g., `http://ice-rest-catalog:5000`). |
| `ICEBERG_AUTH_HEADER` | yes | Iceberg auth header (e.g., `Authorization: Bearer <token>`). |
| `ICEBERG_REGION` | no | Iceberg region (default `us-east-1`). |
| `OBJECT_STORAGE_CLUSTER` | no | Swarm cluster name; when set, enables swarm queries. |
| `SKIP_LOAD` | no | Set to `1` to skip loading (if data already exists). |
| `LOAD_TIME_SECONDS` | no | Override the printed load time. |
| `DATA_SIZE_BYTES` | no | Override the printed data size. |
| `EXTRA_SETTINGS` | no | Extra `clickhouse-client` settings (passed to `run.sh`). |

## Table definition

`create.sql` is a template and is rendered by `benchmark.sh` using the environment variables above.

```sql
set write_full_path_in_iceberg_metadata=1;
SET allow_experimental_insert_into_iceberg=1;

CREATE TABLE ice_direct.`clickbench.hits5`
(
  ...
)
ENGINE = IcebergS3('__ICEBERG_TABLE_S3_PATH__')
ORDER BY (CounterID, EventDate, UserID, EventTime, WatchID)
SETTINGS
  storage_catalog_type = 'rest',
  storage_catalog_url = '__ICEBERG_REST_URL__',
  storage_warehouse = '__ICEBERG_WAREHOUSE__',
  storage_auth_header = '__ICEBERG_AUTH_HEADER__',
  storage_region = '__ICEBERG_REGION__';
```

## Data loading

The data load uses 100 partitioned Parquet files from the public ClickBench dataset (1M rows each, ~100 MB compressed on average).

`benchmark.sh` generates and runs the following pattern:

```sql
SET remote_filesystem_read_prefetch=0,
    input_format_parquet_memory_high_watermark=429496729,
    max_threads=1,
    max_insert_threads=1;

INSERT INTO ice_direct.`clickbench.hits5`
SELECT * FROM s3('https://clickhouse-public-datasets.s3.eu-central-1.amazonaws.com/hits_compatible/athena_partitioned/hits_0.parquet', NOSIGN)
ORDER BY CounterID, EventDate, UserID, EventTime, WatchID;

-- repeats for hits_1.parquet ... hits_99.parquet
```

## Running the benchmark

From the `altinity-antalya` directory:

```bash
export ALTINITY_HOST=demo-clickbench.aws-us-west-2.dev.altinity.cloud
export ALTINITY_PASSWORD=REPLACE_ME
export ICEBERG_TABLE_S3_PATH=s3://aws-demo-iceberg/clickbench/hits5/
export ICEBERG_WAREHOUSE=s3://aws-demo-iceberg
export ICEBERG_REST_URL=http://ice-rest-catalog:5000
export ICEBERG_AUTH_HEADER='Authorization: Bearer REPLACE_ME'

./benchmark.sh
```

To enable swarm acceleration:

```bash
export OBJECT_STORAGE_CLUSTER=swarm-demo
./benchmark.sh
```

## Query set

Queries are static and stored in `queries.sql`. They target `ice_direct.\`clickbench.hits5\`` directly and match the ClickBench suite.

## Results provided

The results in `results/` were captured with and without the swarm enabled. Each file records the swarm configuration in the `machine` field.

The recorded values used in `results/` were obtained with the following queries:

```sql
SELECT
    p,
    sum(s),
    max(t),
    sum(c)
FROM
(
    SELECT
        _path AS p,
        any(_size) AS s,
        any(_time) AS t,
        count() AS c
    FROM ice_direct.`clickbench.hits5`
    GROUP BY 1
) AS sq
GROUP BY 1
    WITH TOTALS
ORDER BY 3 ASC;
```

```sql
SELECT sum(query_duration_ms)
FROM system.query_log
WHERE (query_kind = 'Insert')
  AND (event_time >= '2026-02-02 18:31:09')
  AND (event_time <= '2026-02-02 19:15:56')
GROUP BY query_id
    WITH TOTALS;
```

Totals used in `results/`:

- `data_size`: `10603509873` bytes
- `load_time`: `1362.858` seconds

## Caching mode

These results are marked as `lukewarm-cold-run` because the database is not restarted and OS caches are not dropped between first runs.

# Scylla vs Cassandra — Tech Share Demo

A self-contained Docker demo that runs identical stress workloads against ScyllaDB and Apache Cassandra, then compares throughput and latency side-by-side in Grafana.

## Prerequisites

- Docker Desktop (with at least 10 GB RAM allocated)
- `make`

> **macOS note:** `make monitoring` automatically fixes the Docker VM's AIO kernel limit
> (`fs.aio-max-nr`) which is required for Scylla to start. It also uses the
> `--reactor-backend=epoll` flag recommended for Docker Desktop on macOS.

## Quick Start

```bash
make monitoring      # Start databases + Prometheus + Grafana
make stress-live     # Run parallel stress against both (watch in Grafana)
make clean           # Tear everything down
```

## What Gets Compared

Both databases run in containers with **identical resource limits** (4 CPUs, 4 GB RAM). A separate `stress-runner` container runs `cassandra-stress` against both databases, ensuring equal network distance for a fair comparison.

`make stress-live` runs two phases back-to-back:

| Phase | Workload | Description |
|-------|----------|-------------|
| 1 | **write** | 5M inserts, 500 threads, 10KB rows |
| 2 | **mixed** | 5M ops (25% write, 75% read), 500 threads, 10KB rows |

You can tune the stress test:

```bash
make stress-live LIVE_OPS=2000000 THREADS=200
```

## Demo Flow (for the talk)

### Before the talk (~5 min)

```bash
make monitoring   # Start databases + Grafana + Prometheus (Cassandra takes ~60-90s)
```

Open http://localhost:3000 and navigate to the **"Head to Head: Scylla vs Cassandra"** dashboard.

### During the talk

**1. What is ScyllaDB? (5 min)**

- Drop-in replacement for Apache Cassandra (same CQL query language, same drivers)
- Written in C++ using the Seastar framework instead of Java
- **Shard-per-core architecture:** each CPU core owns its own shard of data and memory — no locks, no GC pauses, no thread contention
- Pitch: same ops with 5-10x fewer nodes, predictable P99 latency

**2. Quick CQL demo (3 min)**

```bash
make cqlsh-scylla
```

```sql
CREATE KEYSPACE demo WITH replication = {'class': 'SimpleStrategy', 'replication_factor': 1};
USE demo;

CREATE TABLE events (
    user_id UUID,
    event_time TIMESTAMP,
    event_type TEXT,
    payload TEXT,
    PRIMARY KEY (user_id, event_time)
) WITH CLUSTERING ORDER BY (event_time DESC);

INSERT INTO events (user_id, event_time, event_type, payload)
VALUES (uuid(), toTimestamp(now()), 'page_view', '{"page": "/home"}');

SELECT * FROM events;
```

Talk about:
- **Partition key** (`user_id`) — determines which node/shard owns the data
- **Clustering key** (`event_time DESC`) — determines sort order within a partition
- "Your data model IS your query" — you design tables around access patterns

**3. Head-to-head stress test with live Grafana (10 min)**

With the "Head to Head" dashboard open in Grafana, start the stress test:

```bash
make stress-live
```

This runs two phases against both databases in parallel. While it runs, walk the audience through the Grafana panels:

- **Write/Read Throughput** — Scylla's green line climbing higher than Cassandra's red line
- **Write/Read Latency P99** — watch for Cassandra's spikes during GC pauses
- **Scylla: Reactor Utilization** — each CPU shard doing balanced work (the shard-per-core story)
- **Cassandra: GC Pauses** — the JVM garbage collector kicking in periodically (this is what Scylla eliminates)
- **Memory panels** — Scylla's deterministic memory management vs Cassandra's JVM heap sawtooth

Key things to highlight:
- **Throughput (ops/sec):** Scylla typically 2-5x higher on identical hardware
- **P99 latency:** Scylla's tail latency is much more predictable (no GC pauses)
- **The GC story:** Cassandra's GC panel shows why Java databases have latency spikes

**4. Wrap up (3 min)**

Key takeaways:
- Scylla is a drop-in Cassandra replacement with dramatically better performance per node
- The shard-per-core architecture eliminates the JVM's biggest weakness (GC pauses)
- Same CQL, same ecosystem, same drivers — low migration barrier
- Best fit: high write throughput, time-series data, event stores, anything needing predictable P99

When NOT to use Scylla:
- You need complex joins or multi-table transactions (use Postgres)
- Your dataset fits in a single Postgres instance
- You need strong consistency across every write (Scylla supports LWT but it's expensive)

## Gotchas Worth Mentioning

These make good Q&A answers:

- **Data modeling > tuning:** Most perf issues are bad partition keys, not config
- **Large partitions are the enemy:** Keep partitions under ~100 MB
- **Tombstones (deletes) accumulate:** Scylla inherits Cassandra's tombstone model
- **Use shard-aware drivers:** Scylla's official drivers route queries directly to the owning shard, skipping the coordinator hop

## Project Structure

```
Makefile                           # All demo commands
docker-compose.yml                 # Scylla + Cassandra (matched resources)
docker-compose.monitoring.yml      # Adds Prometheus + Grafana + JMX exporter
monitoring/
  prometheus.yml                   # Scrape config for Scylla + Cassandra
  cassandra-jmx.yml               # JMX exporter config for Cassandra metrics
  grafana/
    provisioning/                  # Auto-provisions Prometheus datasource
    dashboards/
      head-to-head.json            # Side-by-side Scylla vs Cassandra comparison
scripts/
  wait-for-cql.sh                  # Polls CQL readiness with timeout
  run-stress.sh                    # Runs cassandra-stress inside containers
```

## Resources

- [ScyllaDB Docs](https://docs.scylladb.com/)
- [Scylla University (free courses)](https://university.scylladb.com/)
- [cassandra-stress documentation](https://cassandra.apache.org/doc/latest/cassandra/tools/cassandra_stress.html)
- [Scylla vs Cassandra architecture](https://www.scylladb.com/product/technology/)

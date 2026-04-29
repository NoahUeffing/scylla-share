.PHONY: monitoring stress-live wait fix-aio down clean cqlsh-scylla cqlsh-cassandra

THREADS  ?= 200
LIVE_OPS ?= 5000000

# ─── Monitoring + Grafana ─────────────────────────────────────────────

monitoring: fix-aio
	docker compose -f docker-compose.yml -f docker-compose.monitoring.yml up -d
	$(MAKE) wait
	@echo ""
	@echo "Grafana:    http://localhost:3000  (admin / admin)"
	@echo "Prometheus: http://localhost:9090"
	@echo ""
	@echo "Open the 'Head to Head' dashboard, then run 'make stress-live' to watch real-time."

# ─── Live stress for Grafana ──────────────────────────────────────────

stress-live:
	@echo ""
	@echo "Phase 1: Write workload (populates data for reads)"
	@echo "────────────────────────────────────────────────────"
	@./scripts/run-stress.sh scylla-demo write $(LIVE_OPS) $(THREADS) &
	@./scripts/run-stress.sh cassandra-demo write $(LIVE_OPS) $(THREADS)
	@wait
	@echo ""
	@echo "Phase 2: Mixed workload (25% write, 75% read)"
	@echo "────────────────────────────────────────────────────"
	@./scripts/run-stress.sh scylla-demo mixed $(LIVE_OPS) $(THREADS) &
	@./scripts/run-stress.sh cassandra-demo mixed $(LIVE_OPS) $(THREADS)
	@wait
	@echo ""
	@echo "Done. Check Grafana for the results."

# ─── Utilities ────────────────────────────────────────────────────────

wait:
	@./scripts/wait-for-cql.sh scylla-demo 120
	@./scripts/wait-for-cql.sh cassandra-demo 180

fix-aio:
	@docker run --privileged --rm alpine sysctl -w fs.aio-max-nr=1048576 >/dev/null 2>&1 || true

down:
	docker compose -f docker-compose.yml -f docker-compose.monitoring.yml down -v 2>/dev/null || true

cqlsh-scylla:
	docker exec -it scylla-demo cqlsh

cqlsh-cassandra:
	docker exec -it cassandra-demo cqlsh

clean: down

# ─── Help ─────────────────────────────────────────────────────────────

help:
	@echo "Scylla vs Cassandra Demo"
	@echo ""
	@echo "Usage:"
	@echo "  make monitoring        Start databases + Grafana + Prometheus"
	@echo "  make stress-live       Run parallel stress against both (watch in Grafana)"
	@echo "  make cqlsh-scylla      Open CQL shell to Scylla"
	@echo "  make cqlsh-cassandra   Open CQL shell to Cassandra"
	@echo "  make clean             Tear down all containers"
	@echo ""
	@echo "Tunables (override with make VAR=value):"
	@echo "  LIVE_OPS=5000000       Operations per stress phase"
	@echo "  THREADS=500            Concurrent stress threads"

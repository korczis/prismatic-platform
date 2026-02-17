# AI DRIFT MVP - DETAILNÍ PRODUCTION PLÁN

**Typ nasazení**: On-premise (jeden zákazník = jedna instance)
**Timeline**: **6 týdnů** (29 pracovních dní)
**Tým**: 2 senior Elixir developers
**Cíl**: Production-ready nasazení u zákazníka
**Datum vytvoření**: 2026-02-04

---

## 🎯 EXECUTIVE SUMMARY

Máme **7 fází** práce od databáze až po finální testování.

**Klíčové rozhodnutí:**
- ✅ Multi-tenant **NENÍ potřeba** (on-prem = 1 zákazník)
- ✅ Zaměříme se na **9 kritických problémů** (ne 10)
- ✅ Timeline: **6 týdnů** realistický

**Kritické problémy k vyřešení:**
1. FAKE DATA EVERYWHERE - Dashboard shows mock data
2. DATA NOT PERSISTING - Everything in-memory only
3. ALERTING NOT WORKING - Webhooks log but don't send
4. NO SECURITY - Rate limiting, auth missing
5. FAKE STATISTICS - Simplified algorithms
6. EMPTY GOVERNANCE - Returns static strings
7. FAKE TESTS - Test stubs, not real functionality
8. NO BACKGROUND JOBS - No Oban, no partitioning
9. NO ENCRYPTION - Hardcoded keys

---

## 📅 TIMELINE OVERVIEW

```
┌─────────────────────────────────────────────────────┐
│ Week 1-2: Database & Dashboard (Foundation)        │ 🔴 CRITICAL PATH
├─────────────────────────────────────────────────────┤
│ Week 3:   Alerting + Security Start                 │ 🔴 CRITICAL PATH
├─────────────────────────────────────────────────────┤
│ Week 4:   Statistics + Security Finish              │ 🟡 PARALLEL WORK
├─────────────────────────────────────────────────────┤
│ Week 5:   Background Jobs + Statistics Validation   │ 🟡 PARALLEL WORK
├─────────────────────────────────────────────────────┤
│ Week 6:   Final Integration & Testing               │ 🔴 CRITICAL PATH
└─────────────────────────────────────────────────────┘
```

---

## PHASE 1: Database Foundation (5 dní)

### Goal
Opravíme "data se neukládají" - vše půjde do PostgreSQL

### Team Assignment
- **Developer A**: Repo, EventStore, AlertStore
- **Developer B**: Schemas, BaselineStore, RiskScoreStore

### Tasks

#### Developer A Tasks

**1.1 Fix Repo Configuration & Start** (4 hours)
- **File**: `lib/ai_drift_standalone/application.ex`
- **Current**: Repo not started in supervision tree
- **Change**: Add `AiDrift.Repo` to children list in `Application.start/2`
- **Test**: `mix ecto.create && mix ecto.migrate` runs without errors
- **Dependencies**: PostgreSQL installed and running

**1.2 Fix EventStore Repo Operations** (8 hours)
- **File**: `lib/ai_drift/ai_drift/storage/event_store.ex`
- **Current**: Repo operations commented/mocked (lines 275-330)
- **Change**: Implement actual `Ecto.Adapters.SQL.query!/2` calls for table creation, partitioning
- **Test**: `AiDrift.Storage.EventStore.setup_storage()` creates tables
- **Dependencies**: Task 1.1 complete

**1.3 Fix Alert Storage Persistence** (4 hours)
- **File**: `lib/ai_drift/ai_drift/storage/alert_store.ex`
- **Current**: ETS-only storage
- **Change**: Add Alert schema, implement database operations
- **Test**: `AlertStore.store_alert(alert)` saves to `ai_drift_alerts` table
- **Dependencies**: Migration `20260131150913_create_alerts_table.exs`

#### Developer B Tasks

**1.4 Implement Event Schema & Changeset** (6 hours)
- **File**: `lib/ai_drift/ai_drift/core/event.ex`
- **Current**: Missing Ecto.Schema definition
- **Change**: Add proper schema with all fields, implement `changeset/2` with validations
- **Test**: `AiDrift.Core.Event.changeset(%Event{}, params)` validates correctly
- **Dependencies**: Migration `20260129000001_create_ai_drift_tables.exs` exists

**1.5 Implement Baseline Schema & Storage** (6 hours)
- **File**: `lib/ai_drift/ai_drift/storage/baseline_store.ex`
- **Current**: In-memory ETS storage only
- **Change**: Add Ecto schema, implement `save_baseline/2` with Repo.insert
- **Test**: `BaselineStore.save_baseline(tenant_id, baseline_data)` persists to DB
- **Dependencies**: Migration exists for baselines table

**1.6 Implement Risk Score Persistence** (4 hours)
- **File**: `lib/ai_drift/ai_drift/storage/risk_score_store.ex`
- **Current**: Memory-only storage
- **Change**: Add RiskScore schema, database operations
- **Test**: `RiskScoreStore.store_score(system_id, score)` persists
- **Dependencies**: Migrations complete

### Success Criteria

```bash
# Restart aplikace
mix phx.server

# Data zůstanou
psql ai_drift_standalone_dev -c "SELECT COUNT(*) FROM ai_drift_events;"
# Musí vrátit počet eventů (ne 0)
```

### Deliverables
- [ ] Working PostgreSQL connection
- [ ] All 6 storage modules using Repo
- [ ] Data persists across restarts
- [ ] `mix test test/ai_drift/storage/` passes

### Risk Mitigation
- **Risk**: Database connection issues
- **Mitigation**: Test with Docker PostgreSQL first, document connection strings

---

## PHASE 2: Dashboard Real Data (4 dny)

### Goal
Odstraníme fake data z dashboardu - ukáže real metrics

### Team Assignment
- **Developer A**: Recent Drifts, Risk Summary
- **Developer B**: Systems Query, Metrics, PubSub

### Tasks

#### Developer B Tasks

**2.1 Replace Mock Systems with DB Query** (4 hours)
- **File**: `lib/ai_drift_web/ai_drift_web/live/dashboard_live.ex`
- **Current**: Lines 402-409 return hardcoded systems
- **Change**: Query from DecisionRegistry or events table for unique `system_ids`
- **Test**: Dashboard shows actual systems from database
- **Dependencies**: Phase 1 complete

**2.2 Implement Real Metrics Calculation** (6 hours)
- **File**: `lib/ai_drift_web/ai_drift_web/live/dashboard_live.ex`
- **Current**: Lines 412-424 return fake metrics
- **Change**: Implement actual database aggregation queries
- **Test**: Metrics update when new events added to database
- **Dependencies**: EventStore has data

**2.3 Add Real-time PubSub Updates** (4 hours)
- **File**: `lib/ai_drift_web/ai_drift_web/live/dashboard_live.ex`
- **Current**: Timer-based refresh only
- **Change**: Subscribe to `Phoenix.PubSub` for drift events
- **Test**: Dashboard updates immediately when drift detected
- **Dependencies**: PubSub configured

#### Developer A Tasks

**2.4 Fix Recent Drifts Query** (4 hours)
- **File**: `lib/ai_drift_web/ai_drift_web/live/dashboard_live.ex`
- **Current**: Lines 427-447 return mock drift events
- **Change**: Query actual `drift_detections` table with proper ordering
- **Test**: Recent drifts show real detected events
- **Dependencies**: DriftDetection schema exists

**2.5 Implement Risk Summary Aggregation** (6 hours)
- **File**: `lib/ai_drift_web/ai_drift_web/live/dashboard_live.ex`
- **Current**: Lines 450-465 mock risk summary
- **Change**: Calculate from `risk_scores` table, implement trend detection
- **Test**: Risk scores reflect actual system state
- **Dependencies**: RiskScoreStore working

### Success Criteria

```bash
# Otevřít dashboard http://localhost:4005
# Přidat nový event:
curl -X POST http://localhost:4005/api/drift/events \
  -H "Content-Type: application/json" \
  -d '{"event_type": "inference", "system_id": "test-system", ...}'

# Dashboard se updatuje do 5 sekund
```

### Deliverables
- [ ] Dashboard shows real systems
- [ ] Metrics calculated from database
- [ ] Live updates via PubSub
- [ ] No hardcoded data in dashboard

### Risk Mitigation
- **Risk**: Query performance with large datasets
- **Mitigation**: Add database indexes, implement pagination

---

## PHASE 3: Real Alerting (5 dní)

### Goal
Webhooky a emaily opravdu pošleme (ne jen log)

### Team Assignment
- **Developer A**: HTTP Client, AlertManager Dispatch
- **Developer B**: Email, Retry Logic, Config UI

### Tasks

#### Developer A Tasks

**3.1 Fix Webhook HTTP Client** (6 hours)
- **File**: `lib/ai_drift/ai_drift/integrations/webhook_notifier.ex`
- **Current**: Lines 33-38 just log, don't send
- **Change**: Use `HTTPoison.post` with retry logic
- **Test**: `WebhookNotifier.send_notification(url, data)` returns actual HTTP response
- **Dependencies**: `HTTPoison` in `mix.exs`

**3.2 Add Alert Manager Dispatch** (6 hours)
- **File**: `lib/ai_drift/ai_drift/alerting/alert_manager.ex`
- **Current**: Missing actual dispatch logic
- **Change**: Implement `send_notification/1` that routes to webhook/email
- **Test**: Alerts trigger appropriate notifications
- **Dependencies**: Tasks 3.1 & 3.3 complete

#### Developer B Tasks

**3.3 Implement Email Notifications** (8 hours)
- **File**: NEW - `lib/ai_drift/ai_drift/integrations/email_notifier.ex`
- **Current**: Doesn't exist
- **Change**: Create Swoosh-based email sender with templates
- **Test**: Emails arrive in configured mailbox
- **Dependencies**: Swoosh configured in `config/runtime.exs`

**3.4 Implement Retry & Circuit Breaker** (4 hours)
- **File**: `lib/ai_drift/ai_drift/resilience/circuit_breaker.ex`
- **Current**: Basic implementation
- **Change**: Add exponential backoff, failure tracking
- **Test**: Failed webhooks retry with backoff
- **Dependencies**: None

**3.5 Add Alert Configuration UI** (6 hours)
- **File**: NEW - `lib/ai_drift_web/ai_drift_web/live/alerts_config_live.ex`
- **Current**: No configuration UI
- **Change**: LiveView for webhook/email configuration
- **Test**: Users can configure alert destinations
- **Dependencies**: Alert storage working

### Success Criteria

```bash
# Trigger alert
AiDrift.AlertManager.trigger_alert(%{
  severity: :high,
  system_id: "test-system",
  message: "Test alert"
})

# Webhook dorazí na webhook.site
# Email dorazí do mailboxu
```

### Deliverables
- [ ] Webhooks send real HTTP requests
- [ ] Email notifications work
- [ ] Retry logic for failed alerts
- [ ] Configuration UI for alerts

### Risk Mitigation
- **Risk**: External service failures
- **Mitigation**: Circuit breaker, local queue for retry

---

## PHASE 4: Security (4 dny)

### Goal
Basic security pro on-premise (API keys, rate limiting)

### Team Assignment
- **Developer A**: Authentication, Config, Audit
- **Developer B**: Rate Limiting, RBAC

### Tasks

#### Developer A Tasks

**4.1 Implement API Key Authentication** (8 hours)
- **File**: NEW - `lib/ai_drift_web/ai_drift_web/plugs/api_auth.ex`
- **Current**: No authentication
- **Change**: Create Plug for API key validation from header or config
- **Test**: Unauthorized requests return 401
- **Dependencies**: None

**4.2 Secure Configuration Management** (4 hours)
- **File**: `config/runtime.exs`
- **Current**: Hardcoded values
- **Change**: Use environment variables for secrets (API keys, DB passwords)
- **Test**: Application starts with env vars only
- **Dependencies**: None

**4.3 Implement Audit Logging** (4 hours)
- **File**: NEW - `lib/ai_drift/ai_drift/audit/logger.ex`
- **Current**: No audit trail
- **Change**: Log all API calls and config changes to database
- **Test**: Audit entries saved to `ai_drift_audit_trail` table
- **Dependencies**: Audit table migration

#### Developer B Tasks

**4.4 Add Rate Limiting** (6 hours)
- **File**: NEW - `lib/ai_drift_web/ai_drift_web/plugs/rate_limiter.ex`
- **Current**: No rate limiting
- **Change**: Implement token bucket algorithm with ETS
- **Test**: Excessive requests get 429 response
- **Dependencies**: None

**4.5 Add Basic RBAC** (6 hours)
- **File**: NEW - `lib/ai_drift/ai_drift/auth/rbac.ex`
- **Current**: No role-based access
- **Change**: Simple admin/viewer roles with permission checks
- **Test**: Viewers can't modify configurations
- **Dependencies**: User table migration

### Success Criteria

```bash
# Bez API key = 401
curl http://localhost:4005/api/drift/events
# => 401 Unauthorized

# S API key = 200
curl -H "X-API-Key: abc123" http://localhost:4005/api/drift/events
# => 200 OK

# 100 requests/second = 429
for i in {1..150}; do curl -H "X-API-Key: abc123" http://localhost:4005/api/health & done
# => některé dostanou 429 Too Many Requests
```

### Deliverables
- [ ] API authentication required
- [ ] Rate limiting prevents abuse
- [ ] Secrets in environment variables
- [ ] Audit trail of all actions

### Risk Mitigation
- **Risk**: Lost API keys
- **Mitigation**: Key rotation mechanism, multiple keys per customer

---

## PHASE 5: Real Statistics (5 dní)

### Goal
Nahradíme simplified algoritmy za production-ready

### Team Assignment
- **Developer A**: Statistical Tests, Drift Detection
- **Developer B**: KS Test, Performance

### Tasks

#### Developer A Tasks

**5.1 Validate Anderson-Darling Implementation** (8 hours)
- **File**: `lib/ai_drift/ai_drift/statistics/anderson_darling.ex`
- **Current**: Complex but untested implementation
- **Change**: Add comprehensive tests against known datasets, fix any bugs
- **Test**: Results match Python `scipy.stats.anderson_ksamp`
- **Dependencies**: Test data sets from scientific literature

**5.2 Implement Cramer-von Mises Test** (8 hours)
- **File**: `lib/ai_drift/ai_drift/statistics/cramer_von_mises.ex`
- **Current**: Placeholder implementation
- **Change**: Full statistical test implementation with proper p-value calculation
- **Test**: Validate against known test cases from R/Python
- **Dependencies**: None

**5.3 Implement Drift Detection Pipeline** (8 hours)
- **File**: `lib/ai_drift/ai_drift/core/drift_detection.ex`
- **Current**: Simplified detection
- **Change**: Use multiple statistical tests, ensemble decision with confidence scores
- **Test**: Detects known drift patterns in test datasets
- **Dependencies**: Tasks 5.1, 5.2, 5.4 complete

#### Developer B Tasks

**5.4 Add Kolmogorov-Smirnov Test** (6 hours)
- **File**: NEW - `lib/ai_drift/ai_drift/statistics/kolmogorov_smirnov.ex`
- **Current**: Not implemented
- **Change**: Create KS test for two-sample distribution comparison
- **Test**: Matches `scipy.stats.ks_2samp` results
- **Dependencies**: None

**5.5 Add Performance Optimizations** (4 hours)
- **File**: Various statistics modules
- **Current**: No optimization
- **Change**: Profile and optimize hot paths, consider Rust NIFs for heavy computation
- **Test**: Benchmark shows >1000 tests/second
- **Dependencies**: Tasks 5.1-5.4 complete

### Success Criteria

```bash
# Test proti známým datasetům
mix test test/ai_drift/statistics/

# Accuracy >95%
# Performance benchmark: >1000 tests/second
MIX_ENV=test mix run benchmarks/statistics_benchmark.exs
```

### Deliverables
- [ ] All statistical tests validated against R/Python
- [ ] Drift detection accuracy >95%
- [ ] Performance benchmarks documented
- [ ] Test suite with known datasets

### Risk Mitigation
- **Risk**: Statistical accuracy issues
- **Mitigation**: Extensive test datasets, comparison with established libraries

---

## PHASE 6: Background Jobs (3 dny)

### Goal
Přidáme Oban pro background processing a automated maintenance

### Team Assignment
- **Developer A**: Oban Setup, Baseline Jobs, Monitoring
- **Developer B**: Cleanup Jobs, Partition Management

### Tasks

#### Developer A Tasks

**6.1 Integrate Oban Job Processor** (6 hours)
- **File**: `lib/ai_drift_standalone/application.ex`, `mix.exs`
- **Current**: No job processor
- **Change**: Add Oban to supervision tree, create jobs table migration
- **Test**: `Oban.insert/1` schedules jobs, jobs execute
- **Dependencies**: Add `{:oban, "~> 2.17"}` to `mix.exs`

**6.2 Add Baseline Recomputation Job** (6 hours)
- **File**: NEW - `lib/ai_drift/ai_drift/jobs/baseline_computer.ex`
- **Current**: No automatic baseline updates
- **Change**: Hourly Oban job to recompute baselines for all systems
- **Test**: Baselines update automatically every hour
- **Dependencies**: Oban configured, BaselineManager working

**6.3 Add Job Monitoring Dashboard** (4 hours)
- **File**: NEW - `lib/ai_drift_web/ai_drift_web/live/jobs_live.ex`
- **Current**: No visibility into jobs
- **Change**: LiveView showing job status from Oban tables
- **Test**: Dashboard shows running/completed/failed jobs
- **Dependencies**: Oban running

#### Developer B Tasks

**6.4 Implement TTL Cleanup Job** (4 hours)
- **File**: NEW - `lib/ai_drift/ai_drift/jobs/ttl_cleanup.ex`
- **Current**: No automated cleanup
- **Change**: Daily Oban job to delete events older than 90 days
- **Test**: Events older than 90 days removed from database
- **Dependencies**: Oban configured

**6.5 Implement Partition Management** (4 hours)
- **File**: NEW - `lib/ai_drift/ai_drift/jobs/partition_manager.ex`
- **Current**: No partition management
- **Change**: Monthly Oban job to create new partitions, drop old ones
- **Test**: New monthly partitions created automatically
- **Dependencies**: Table partitioning enabled in EventStore

### Success Criteria

```bash
# Oban dashboard
open http://localhost:4005/oban

# Jobs běží automaticky
Oban.all_jobs() |> length()  # > 0

# Old data se čistí
# Wait 24 hours, verify events > 90 days are deleted
```

### Deliverables
- [ ] Oban processing background jobs
- [ ] Automated data cleanup working
- [ ] Baseline recomputation running
- [ ] Job monitoring dashboard functional

### Risk Mitigation
- **Risk**: Job failures block processing
- **Mitigation**: Oban's built-in retry and dead letter queue

---

## PHASE 7: Final Testing (3 dny)

### Goal
End-to-end testy, dokumentace, Docker deployment ready

### Team Assignment
- **Both Developers**: Pair programming on all tasks

### Tasks

**7.1 End-to-End Integration Tests** (8 hours)
- **File**: NEW - `test/integration/full_flow_test.exs`
- **Current**: No integration tests
- **Change**: Test complete flow from event ingestion → drift detection → alert delivery
- **Test**: Full pipeline works end-to-end without errors
- **Dependencies**: All phases complete

**7.2 Load Testing & Performance** (6 hours)
- **File**: NEW - `benchmarks/load_test.exs`
- **Current**: No load testing
- **Change**: Simulate 10,000 events/second sustained load
- **Test**: System handles load without degradation, < 100ms p99 latency
- **Dependencies**: All optimizations complete

**7.3 Documentation & Deployment Guide** (6 hours)
- **File**: NEW - `docs/ON_PREMISE_DEPLOYMENT.md`
- **Current**: No deployment docs
- **Change**: Complete installation, configuration, and troubleshooting guide
- **Test**: Fresh deployment using only docs succeeds
- **Dependencies**: None

**7.4 Docker Container & Compose** (4 hours)
- **File**: NEW - `Dockerfile`, `docker-compose.yml`
- **Current**: No containerization
- **Change**: Multi-stage Docker build, compose for PostgreSQL + app
- **Test**: `docker-compose up` starts everything successfully
- **Dependencies**: None

**7.5 Final Security Audit** (4 hours)
- **File**: Various
- **Current**: Unknown vulnerabilities
- **Change**: Run `mix sobelow`, `mix deps.audit`, fix issues
- **Test**: No high/critical vulnerabilities reported
- **Dependencies**: All code complete

### Success Criteria

```bash
# Load test
mix run benchmarks/load_test.exs
# => 10,000 events/second handled
# => p99 latency < 100ms

# Docker deployment
docker-compose up
# => System starts in < 5 minutes
# => Health check passes

# Security scan
mix sobelow --config
mix deps.audit
# => Zero high/critical issues
```

### Deliverables
- [ ] All integration tests passing (0 failures)
- [ ] Load test results documented
- [ ] Deployment guide complete
- [ ] Docker images built and tested
- [ ] Security audit passed

### Risk Mitigation
- **Risk**: Hidden integration issues discovered late
- **Mitigation**: Extensive testing in staging environment, gradual rollout

---

## RESOURCE ALLOCATION

### Week 1-2: Foundation (CRITICAL PATH)
- **Both developers** on Database + Dashboard
- Nothing else can proceed until this is done

### Week 3: Split Work (CRITICAL PATH)
- **Dev A**: Alerting (core feature)
- **Dev B**: Security (deployment requirement)

### Week 4-5: Parallel Work
- **Dev A**: Statistics validation
- **Dev B**: Security finish → Background Jobs

### Week 6: Final Integration (CRITICAL PATH)
- **Pair programming** on testing and deployment

---

## SUCCESS CRITERIA

Po 6 týdnech MUSÍME mít:

```
✅ Data persist to PostgreSQL (zero loss on restart)
✅ Dashboard shows real data (no mocks)
✅ Alerts actually send (webhooks + email deliver)
✅ API requires authentication (API keys work)
✅ Rate limiting works (no DDoS vulnerability)
✅ Statistics accurate (>95% drift detection)
✅ Background jobs running (cleanup + baselines)
✅ Docker deployment ready (<30 min setup)
✅ Load test passed (10k events/s sustained)
✅ Security audit clean (zero critical issues)
✅ Deployment docs complete (deployable by customer)
```

---

## COST ESTIMATE

### Labor Cost
- **2 senior Elixir developers** × 6 weeks × 5 days × 8 hours = 480 hours
- **Rate**: €100/hour (senior developer in EU)
- **Total**: ~€48,000

### Alternative: Fast-Track (4 weeks, higher risk)
- Same team, compressed timeline
- **Total**: ~€32,000
- **Risk**: Higher technical debt, less testing

---

## DEPLOYMENT READINESS

### Po 6 týdnech můžeme:
1. ✅ Nasadit u prvního zákazníka on-premise
2. ✅ Poskytnout 1-day training pro zákazníka
3. ✅ Nabídnout 30-day support window
4. ✅ Remote monitoring přes Oban dashboard

### Co zákazník potřebuje:
- **Hardware**: 4 CPU cores, 8GB RAM, 100GB SSD
- **OS**: Ubuntu 22.04 LTS (or Debian 11+)
- **Software**: Docker 20+, Docker Compose
- **Network**: Outbound HTTPS for webhooks/email

### Deployment Timeline:
1. **Day 1**: Docker setup, initial configuration (2 hours)
2. **Day 1**: Data migration and testing (2 hours)
3. **Day 2**: Training session (4 hours)
4. **Week 1**: Monitoring and adjustment
5. **Week 2-4**: Ongoing support

---

## NEXT ACTIONS

### Dnes (Day 0):
1. ✅ Approve tento plán
2. ✅ Přidělit 2 senior Elixir developers full-time
3. ✅ Setup project tracking (GitLab issues for each task)
4. ✅ Create Git feature branches (`phase-1-database`, etc.)

### Zítra (Day 1):
1. ✅ Start Phase 1: Database Foundation
2. ✅ Daily standup 9:00 CET
3. ✅ Dev A: Task 1.1 (Repo setup)
4. ✅ Dev B: Task 1.4 (Event schema)

### Tento týden (Week 1):
1. ✅ Complete Phase 1 (all 6 tasks)
2. ✅ Demo na konci týdne (Friday 16:00)
3. ✅ Verify: Data persists across restarts

### Příští týden (Week 2):
1. ✅ Complete Phase 2 (Dashboard real data)
2. ✅ Demo: Real-time dashboard with live data
3. ✅ Start Phase 3 preparation (webhook testing environment)

---

## RISK REGISTER

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Database performance issues | Medium | High | Early load testing, indexing strategy |
| External service downtime | High | Medium | Circuit breaker, retry logic, local queue |
| Developer availability | Low | Critical | Cross-training, documentation |
| Scope creep | Medium | High | Strict phase gates, no new features |
| Integration bugs | High | Medium | Extensive testing, staging environment |
| Timeline slippage | Medium | High | Weekly demos, early risk identification |

---

## ROLLBACK STRATEGY

Každá fáze vytvoří tagged Git commit. Pokud narazíme na problémy:

1. **Revert to previous phase tag**
   ```bash
   git checkout phase-N-complete
   ```

2. **Fix issues in feature branch**
   ```bash
   git checkout -b fix/phase-N-issue
   ```

3. **Re-test thoroughly**
   ```bash
   mix test --cover
   mix dialyzer
   ```

4. **Merge when stable**
   ```bash
   git merge fix/phase-N-issue
   git tag phase-N-complete-fixed
   ```

---

## POST-DEPLOYMENT SUPPORT

### Week 1 (Critical Period)
- Daily monitoring and check-ins
- Immediate hotfixes for critical issues
- Performance tuning based on real usage

### Week 2-4 (Stabilization)
- Weekly reviews with customer
- Performance optimization
- Documentation updates

### Month 2+ (Maintenance)
- Monthly updates and feature additions
- Quarterly security audits
- Ongoing support via ticketing system

---

## ZÁVĚR

**Můžeme to stihnout?** ✅ **ANO - s vysokou důvěrou**

- **6 týdnů** je realistický timeline s rezervou
- **Plán je extrémně konkrétní** (file paths, test commands, success criteria)
- **Žádné unknown unknowns** - všechny problémy jsou identifikované
- **On-premise deployment zjednodušuje** situaci (no multi-tenancy)
- **Dva senior developers** jsou dostatečný tým

**Next Step**: Approve plán a začít Phase 1 okamžitě.

---

**Plan Authority**: Strategic Command Agent
**Plan Date**: 2026-02-04
**Plan Version**: 1.0
**Classification**: PRODUCTION READY
**Approved By**: _____________
**Start Date**: _____________

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)

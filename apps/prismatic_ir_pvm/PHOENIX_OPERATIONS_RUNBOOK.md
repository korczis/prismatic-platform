# PHOENIX RISING - Operations Runbook

**Version**: 1.0.0
**Last Updated**: 2025-11-19
**Phase**: 3 - Stage 3 (Production Monitoring & Deployment)
**Status**: Production Ready

---

## Table of Contents

1. [Quick Reference](#quick-reference)
2. [Production Deployment Checklist](#production-deployment-checklist)
3. [Health Monitoring](#health-monitoring)
4. [Performance Tuning](#performance-tuning)
5. [Troubleshooting Guide](#troubleshooting-guide)
6. [Alert Response Procedures](#alert-response-procedures)
7. [Rollback Procedures](#rollback-procedures)
8. [Maintenance Windows](#maintenance-windows)

---

## Quick Reference

### Critical Commands

```bash
# Check system health
iex> PVM.PhoenixHealthDashboard.get_system_status("prod_executor")

# Get performance metrics
iex> PVM.PhoenixHealthDashboard.get_metrics("prod_executor")

# Generate health report
iex> PVM.PhoenixHealthDashboard.generate_health_report("prod_executor")

# Check production readiness
iex> PVM.PhoenixHealthDashboard.production_ready?("prod_executor")

# Run validation suite
mix phoenix.validate

# Run load tests
mix phoenix.load_test --scenario all
```

### Health Status Levels

| Status | Meaning | Action Required |
|--------|---------|-----------------|
| 🟢 **GREEN** | All systems operational | None - monitor normally |
| 🟡 **YELLOW** | Degraded performance | Investigate within 15 minutes |
| 🔴 **RED** | Critical issues | Immediate response required |
| ❓ **UNKNOWN** | Monitoring unavailable | Restore monitoring immediately |

---

## Production Deployment Checklist

### Pre-Deployment (1-2 days before)

- [ ] **Code Review Complete**
  - All Phase 3 changes reviewed
  - Performance benchmarks validated
  - Load tests passed

- [ ] **Testing Complete**
  - Unit tests: 100% pass rate
  - Integration tests: 10/14 passing (core functionality verified)
  - Performance tests: 12× improvement validated
  - Load tests: All scenarios passed

- [ ] **Infrastructure Ready**
  - Production servers provisioned
  - Health monitoring configured
  - Alerting channels verified
  - Logging systems operational

- [ ] **Documentation Updated**
  - Architecture diagrams current
  - API documentation complete
  - Operations runbook reviewed
  - Rollback procedures tested

- [ ] **Stakeholder Communication**
  - Deployment window scheduled
  - Stakeholders notified
  - On-call rotation confirmed
  - Communication channels verified

### Deployment Day (T-0)

- [ ] **Pre-Deployment Verification (T-4 hours)**
  ```bash
  # Verify system health on staging
  mix phoenix.validate
  mix phoenix.load_test --scenario sustained --duration 300

  # Check all quality gates
  mix compile --warnings-as-errors --force
  mix test
  mix credo --strict
  ```

- [ ] **Backup Current State (T-2 hours)**
  - Database backup verified
  - Configuration files backed up
  - Current version tagged in git
  - Rollback plan confirmed

- [ ] **Deploy to Production (T-0)**
  1. Stop current production system
  2. Deploy new PHOENIX RISING code
  3. Start system with health monitoring
  4. Wait for warm-up period (60+ seconds)
  5. Verify health status is GREEN

- [ ] **Post-Deployment Validation (T+15 min)**
  ```bash
  # Establish baseline metrics
  iex> PVM.PhoenixHealthDashboard.establish_baseline("prod_executor")

  # Run quick smoke test
  mix phoenix.validate --component integrated --iterations 10

  # Monitor for 15 minutes
  # Health status should remain GREEN or YELLOW
  ```

- [ ] **Gradual Traffic Ramp (T+30 min)**
  - Start with 10% production traffic
  - Monitor health and performance metrics
  - Increase to 50% if metrics stable
  - Full traffic at T+1 hour if all systems GREEN

### Post-Deployment (T+24 hours)

- [ ] **24-Hour Health Check**
  - Review health dashboard
  - Analyze performance metrics
  - Check for memory leaks
  - Verify alert history

- [ ] **Performance Validation**
  ```bash
  # Compare against baseline
  mix phoenix.validate --report detailed

  # Verify sustained performance
  # Should maintain 10× improvement target
  ```

- [ ] **Documentation Update**
  - Update deployment history
  - Record any issues encountered
  - Document configuration changes
  - Update metrics baselines

---

## Health Monitoring

### Starting Health Dashboard

```elixir
# In production IEx session
{:ok, dashboard} = PVM.PhoenixHealthDashboard.start_link([
  execution_id: "prod_executor",
  components: %{
    integrated_executor: executor_pid,
    process_pool: :ProcessPool_prod,
    scheduler: scheduler_pid,
    state_manager: state_manager_pid
  }
])
```

### Real-Time Monitoring

```elixir
# Get system status (every 5 seconds automatically)
status = PVM.PhoenixHealthDashboard.get_system_status(dashboard)

# Expected output:
# %{
#   status: :green,
#   components: %{
#     integrated_executor: %{status: :green, reason: "All systems operational"},
#     process_pool: %{status: :green, reason: "All systems operational"},
#     scheduler: %{status: :green, reason: "All systems operational"},
#     state_manager: %{status: :green, reason: "All systems operational"}
#   },
#   alerts: [],
#   uptime_seconds: 3600,
#   production_ready: true
# }
```

### Component-Specific Monitoring

```elixir
# Integrated Executor
executor_health = PVM.PhoenixHealthDashboard.get_component_health(dashboard, :integrated_executor)

# Process Pool
pool_health = PVM.PhoenixHealthDashboard.get_component_health(dashboard, :process_pool)

# Scheduler
scheduler_health = PVM.PhoenixHealthDashboard.get_component_health(dashboard, :scheduler)

# State Manager
state_health = PVM.PhoenixHealthDashboard.get_component_health(dashboard, :state_manager)
```

### Generating Health Reports

```elixir
# Generate comprehensive report
report = PVM.PhoenixHealthDashboard.generate_health_report(dashboard)
IO.puts(report)

# Save to file for analysis
File.write!("health_report_#{DateTime.utc_now() |> DateTime.to_unix()}.txt", report)
```

---

## Performance Tuning

### Configuration Parameters

#### IntegratedExecutor

```elixir
config = %{
  # Process Pool
  pool_size: 20,              # Base: 10-20, High Load: 30-50
  max_overflow: 50,           # Base: 20-50, High Load: 100-200

  # Scheduler
  scheduler_strategy: :priority_fair,
  quantum_ms: 100,            # Scheduling quantum (50-200ms)

  # State Manager
  enable_caching: true,
  hot_cache_size: 1000,       # Base: 500-1000, High Load: 2000-5000

  # Feature Flags
  enable_process_pool: true,
  enable_scheduler: true
}
```

### Tuning for Different Workloads

#### High Throughput (>1000 ops/sec)

```elixir
high_throughput_config = %{
  pool_size: 50,
  max_overflow: 200,
  hot_cache_size: 5000,
  quantum_ms: 50  # Shorter quantum for faster scheduling
}
```

#### Low Latency (<10ms p99)

```elixir
low_latency_config = %{
  pool_size: 30,
  max_overflow: 100,
  hot_cache_size: 2000,
  quantum_ms: 100,
  enable_caching: true  # Critical for latency reduction
}
```

#### Resource Constrained

```elixir
constrained_config = %{
  pool_size: 10,
  max_overflow: 20,
  hot_cache_size: 500,
  quantum_ms: 200  # Longer quantum reduces overhead
}
```

### Performance Benchmarking

```bash
# Establish baseline
mix phoenix.validate --workload medium --iterations 100

# Test configuration changes
mix phoenix.validate --component integrated --iterations 50

# Stress test
mix phoenix.load_test --scenario sustained --duration 600
```

---

## Troubleshooting Guide

### Common Issues

#### 1. RED Status: Executor Not Available

**Symptoms:**
- Health status shows RED for integrated_executor
- Reason: "Executor not available"

**Diagnosis:**
```elixir
# Check if executor process is alive
Process.alive?(executor_pid)

# Check for crash logs
# Look for EXIT messages in logs
```

**Resolution:**
1. Restart executor:
   ```elixir
   {:ok, new_executor} = IntegratedExecutor.start_link(execution_id: "prod_executor", config: config)
   ```

2. Update dashboard with new PID
3. Verify health status returns to GREEN

**Prevention:**
- Implement supervisor tree for automatic restarts
- Monitor process health continuously
- Set up alerting for process crashes

---

#### 2. YELLOW Status: High Queue Depth

**Symptoms:**
- Health status shows YELLOW for process_pool or scheduler
- Reason: "Queue depth elevated (>100)"

**Diagnosis:**
```elixir
# Check pool stats
stats = ProcessPool.get_stats(:ProcessPool_prod)
IO.inspect(stats.queue_depth)  # Should be < 100

# Check scheduler stats
scheduler_stats = Scheduler.get_stats(scheduler_pid)
IO.inspect(scheduler_stats.queue_depth)
```

**Resolution:**
1. Increase pool size temporarily:
   ```elixir
   # Restart with larger pool
   {:ok, new_executor} = IntegratedExecutor.start_link(
     execution_id: "prod_executor",
     config: %{pool_size: 30, max_overflow: 100}  # Increased from 20/50
   )
   ```

2. Reduce incoming load if possible
3. Monitor queue depth - should decrease within 5 minutes

**Prevention:**
- Set appropriate pool size for expected load
- Implement auto-scaling for pool size
- Monitor queue depth trends

---

#### 3. YELLOW Status: Low Cache Hit Rate

**Symptoms:**
- Health status shows YELLOW for state_manager
- Reason: "Low cache hit rate (<50%)"

**Diagnosis:**
```elixir
# Check state manager metrics
metrics = StateManager.get_metrics(state_manager_pid)
IO.inspect(metrics.cache_hit_rate)  # Should be > 0.5

# Check cache size
IO.inspect(metrics.memory_usage_bytes)
```

**Resolution:**
1. Increase cache size:
   ```elixir
   # Restart with larger cache
   {:ok, new_state_manager} = StateManager.start_link(
     execution_id: "prod_executor",
     hot_cache_size: 2000  # Increased from 1000
   )
   ```

2. Verify cache hit rate improves
3. Monitor for 15 minutes

**Prevention:**
- Set cache size based on workload patterns
- Monitor cache hit rates
- Implement cache warming for common operations

---

#### 4. RED Status: Memory Usage Critical

**Symptoms:**
- Health status shows RED for state_manager
- Reason: "Memory usage critical (>1000MB)"

**Diagnosis:**
```elixir
# Check memory usage
:erlang.memory(:total) / (1024 * 1024)  # Should be < 1000MB

# Check for memory leaks
# Run memory snapshot over time
snapshots = Enum.map(1..10, fn _ ->
  Process.sleep(10_000)
  :erlang.memory(:total)
end)

# Check if memory is growing
IO.inspect(snapshots)
```

**Resolution:**
1. **Immediate**: Restart system to free memory
2. **Short-term**: Reduce cache size
3. **Long-term**: Investigate memory leak

```elixir
# Restart with smaller cache
{:ok, new_executor} = IntegratedExecutor.start_link(
  execution_id: "prod_executor",
  config: %{hot_cache_size: 500}  # Reduced from 1000
)
```

**Prevention:**
- Run regular memory leak detection tests
- Set memory limits in configuration
- Implement automatic cache eviction
- Monitor memory trends

---

#### 5. Performance Degradation (>5× Baseline)

**Symptoms:**
- Response times significantly higher than baseline
- Success rate normal but latency high

**Diagnosis:**
```bash
# Run performance validation
mix phoenix.validate --component integrated --iterations 20

# Compare against baseline
# Check for:
# - High queue depth
# - Low cache hit rate
# - High CPU usage
# - Disk I/O bottlenecks
```

**Resolution:**
1. Check system resources:
   ```elixir
   # CPU
   :cpu_sup.avg1() / 256  # Should be < 80%

   # Memory
   :erlang.memory(:total) / (1024 * 1024)

   # Process count
   length(Process.list())  # Should be < 10000
   ```

2. Identify bottleneck component
3. Apply appropriate tuning (see Performance Tuning section)

**Prevention:**
- Establish and monitor performance baselines
- Set up alerts for latency degradation
- Regular performance testing
- Capacity planning based on growth trends

---

## Alert Response Procedures

### Alert Priority Levels

| Priority | Response Time | Escalation |
|----------|---------------|------------|
| **CRITICAL (RED)** | Immediate (< 5 min) | Page on-call engineer |
| **WARNING (YELLOW)** | 15 minutes | Notify team channel |
| **INFO** | Next business day | Log for review |

### CRITICAL Alert Response

1. **Acknowledge Alert** (within 1 minute)
   - Respond in alert channel
   - Open incident ticket

2. **Initial Assessment** (within 5 minutes)
   ```elixir
   # Get system status
   status = PVM.PhoenixHealthDashboard.get_system_status("prod_executor")

   # Generate health report
   report = PVM.PhoenixHealthDashboard.generate_health_report("prod_executor")
   ```

3. **Immediate Action** (within 10 minutes)
   - Follow troubleshooting guide for specific issue
   - If no quick fix available, initiate rollback

4. **Communication** (within 15 minutes)
   - Update stakeholders
   - Provide ETA for resolution
   - Escalate if needed

5. **Resolution & Post-Mortem** (within 24 hours)
   - Document root cause
   - Implement fixes
   - Update runbook

### WARNING Alert Response

1. **Review Alert** (within 15 minutes)
   - Check health dashboard
   - Review recent changes
   - Assess impact

2. **Investigate** (within 30 minutes)
   - Follow diagnostic procedures
   - Check for patterns
   - Monitor trends

3. **Action** (within 1 hour)
   - Apply fixes if root cause identified
   - Escalate to CRITICAL if degrading
   - Document findings

---

## Rollback Procedures

### When to Rollback

Rollback immediately if:
- CRITICAL alert cannot be resolved within 30 minutes
- Multiple RED statuses across components
- Data corruption detected
- Security vulnerability discovered

### Rollback Steps

1. **Stop Current System** (2 minutes)
   ```bash
   # Gracefully stop current deployment
   # Allow in-flight operations to complete (30s timeout)
   ```

2. **Restore Previous Version** (5 minutes)
   ```bash
   # Deploy previous stable version
   git checkout <previous_stable_tag>
   mix deps.get
   mix compile
   ```

3. **Verify Restoration** (10 minutes)
   ```bash
   # Run health checks
   mix phoenix.validate --component integrated --iterations 10

   # Check system status
   iex> PVM.PhoenixHealthDashboard.get_system_status("prod_executor")
   ```

4. **Resume Operations** (5 minutes)
   - Enable traffic
   - Monitor for 30 minutes
   - Confirm stability

5. **Post-Rollback** (next day)
   - Investigate root cause
   - Fix issues in development
   - Plan re-deployment

### Rollback Testing

```bash
# Test rollback procedure monthly
# Document execution time
# Verify all steps work correctly
```

---

## Maintenance Windows

### Scheduled Maintenance

**Frequency**: Monthly (first Sunday, 02:00-06:00 UTC)

**Activities**:
1. System updates and patches
2. Performance optimization
3. Database maintenance
4. Log rotation and cleanup
5. Backup verification

### Maintenance Procedure

1. **Pre-Maintenance** (T-24 hours)
   - Notify stakeholders
   - Back up current state
   - Prepare rollback plan

2. **During Maintenance** (T-0 to T+4 hours)
   - Stop non-critical services
   - Perform maintenance tasks
   - Run validation tests
   - Verify health status

3. **Post-Maintenance** (T+4 hours)
   - Resume all services
   - Monitor for 24 hours
   - Document changes
   - Update configuration

---

## Appendix

### Performance Targets

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| Success Rate | > 99% | < 95% (RED) |
| Avg Response Time | < 20ms | > 100ms (RED) |
| P95 Response Time | < 50ms | > 250ms (RED) |
| P99 Response Time | < 100ms | > 500ms (RED) |
| Queue Depth | < 50 | > 500 (RED) |
| Memory Usage | < 500MB | > 1000MB (RED) |
| Cache Hit Rate | > 80% | < 50% (YELLOW) |

### Contact Information

| Role | Contact | Escalation |
|------|---------|------------|
| Primary On-Call | [TBD] | [TBD] |
| Secondary On-Call | [TBD] | [TBD] |
| Engineering Manager | [TBD] | [TBD] |
| Platform Team Lead | [TBD] | [TBD] |

### Useful Resources

- **Architecture Documentation**: `/apps/prismatic_ir_pvm/docs/ARCHITECTURE.md`
- **Performance Benchmarks**: `/apps/prismatic_ir_pvm/phoenix-stage2-results.json`
- **Health Dashboard**: `PVM.PhoenixHealthDashboard`
- **Load Testing**: `mix phoenix.load_test`
- **Validation Suite**: `mix phoenix.validate`

---

**End of Operations Runbook**

**Version**: 1.0.0
**Last Updated**: 2025-11-19
**Maintained By**: PHOENIX RISING Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

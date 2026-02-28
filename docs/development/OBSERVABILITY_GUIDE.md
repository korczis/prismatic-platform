# Observability Guide - Prismatic Platform Hygiene & Performance

**Version**: 1.0.0
**Last Updated**: 2025-10-19
**Audience**: Platform Engineers, SREs, Developers
**Classification**: Internal - Operational Runbook

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Reading Metrics](#reading-metrics)
3. [Interpreting Alerts](#interpreting-alerts)
4. [Troubleshooting Workflows](#troubleshooting-workflows)
5. [Dashboard Navigation](#dashboard-navigation)
6. [Common Scenarios](#common-scenarios)
7. [Escalation Procedures](#escalation-procedures)
8. [Performance Baselines](#performance-baselines)
9. [Maintenance Tasks](#maintenance-tasks)

---

## Quick Start

### Accessing Dashboards

**Grafana** (Production): https://grafana.internal.company.com/dashboards/prismatic

**Available Dashboards**:
- **Hygiene Operations** - Scheduler and atom validator performance
- **Quality Gates** - Static analysis and violation tracking
- **Performance Analytics** - System health and resource utilization

### Key Metrics at a Glance

| Metric | Target | Warning | Critical |
|--------|--------|---------|----------|
| **Quality Score** | ≥95 | 80-94 | <80 |
| **Scheduler Latency (p95)** | <100μs | 100-1000μs | >1000μs |
| **Active Timers** | <200 | 200-500 | >500 |
| **Atom Table Usage** | <70% | 70-90% | >90% |
| **Rate Limiter Tokens** | >5 | 1-5 | 0 |

### Emergency Contacts

- **PagerDuty**: Platform team rotation (auto-escalation)
- **Slack**: #alerts-critical (immediate response)
- **Email**: platform-team@company.com (async)

---

## Reading Metrics

### 1. Quality Score

**Location**: Dashboard "Quality Gates Enforcement" → Top left panel

**Calculation**:
```
Quality Score = 100 - (
  (memory_violations × 10) +
  (timing_violations × 5) +
  (guard_violations × 8) +
  (todo_violations × 2)
)
```

**Interpretation**:

| Score | Status | Action Required |
|-------|--------|-----------------|
| 95-100 | **Excellent** ✅ | Continue current practices |
| 80-94 | **Acceptable** ⚠️ | Schedule cleanup sprint |
| 60-79 | **Poor** 🔴 | Immediate team attention |
| <60 | **Critical** 🚨 | Block releases, all-hands cleanup |

**What to Check**:
1. Hover over score to see breakdown by violation type
2. Check "Violations by Type" pie chart for distribution
3. Review "Violation Trend" to see if improving or degrading
4. Examine "Recent Violations" table for specific files/lines

**Example**:
```
Score: 87/100

Breakdown:
- Memory violations: 2 (2 × 10 = 20 points)
- Timing violations: 0
- Guard violations: 1 (1 × 8 = 8 points)
- TODO violations: 0

Total deduction: 28 points → Score: 72/100 (NOT 87, needs review)
```

### 2. Scheduler Latency

**Location**: Dashboard "Hygiene Operations" → Top left panel

**Metrics**:
- **p50 (median)**: Half of operations complete faster than this
- **p95**: 95% of operations complete faster than this
- **p99**: 99% of operations complete faster than this (tail latency)

**Targets**:
- p50: <20μs
- p95: <100μs
- p99: <500μs

**Red Flags**:
- p95 >1ms → System overload or GC pressure
- p99 >5ms → Tail latency issues, investigate outliers
- Spikes correlate with deployments → New code regression

**Troubleshooting**:
```bash
# Check VM scheduler utilization
iex> :erlang.statistics(:scheduler_wall_time)
[{1, 8500000000, 850000000}, ...]  # [scheduler_id, active_time, total_time]

# Calculate utilization
active_time / total_time * 100
# Target: <80% per scheduler

# Check run queue length
iex> :erlang.statistics(:run_queue)
5  # Target: <2 × schedulers
```

### 3. Active Timers

**Location**: Dashboard "Hygiene Operations" → Top right gauge

**What It Measures**: Count of active timers created by `Support.Scheduler` and `Process.send_after`

**Normal Range**: 0-200 timers
**Warning**: 200-500 (gradual growth may indicate leak)
**Critical**: >500 (likely memory leak)

**Common Causes**:
1. **Timer Leak**: Timers created but never cancelled
   ```elixir
   # BAD: Timer never cancelled
   ref = Process.send_after(self(), :work, 1000)
   # If process crashes, timer orphaned

   # GOOD: Store ref and cancel on cleanup
   def init(_opts) do
     ref = Process.send_after(self(), :tick, 1000)
     {:ok, %{timer_ref: ref}}
   end

   def terminate(_reason, state) do
     Process.cancel_timer(state.timer_ref)
     :ok
   end
   ```

2. **Recursive Scheduling Without Limit**: Exponential timer growth
   ```elixir
   # BAD: Unbounded recursion
   def schedule_recursive do
     Process.send_after(self(), :work, 1000)
     schedule_recursive()  # Creates timer every call!
   end

   # GOOD: State-based scheduling
   def handle_info(:work, state) do
     # Do work
     ref = Process.send_after(self(), :work, 1000)
     {:noreply, %{state | timer_ref: ref}}
   end
   ```

**Diagnostic Commands**:
```bash
# List all timers
iex> :erlang.system_info(:check_timers)
[...]

# Count timers per process
iex> processes = Process.list()
iex> Enum.map(processes, fn pid ->
...>   info = Process.info(pid, :message_queue_len)
...>   {pid, info}
...> end) |> Enum.sort_by(fn {_pid, {_, count}} -> count end, :desc) |> Enum.take(10)
```

### 4. Atom Table Usage

**Location**: Performance dashboards → VM metrics

**Query**:
```promql
erlang_vm_atom_count / erlang_vm_atom_limit
```

**Critical Thresholds**:
- <70%: Normal ✅
- 70-90%: Warning ⚠️ (monitor growth rate)
- 90-95%: Critical 🔴 (plan restart)
- >95%: Emergency 🚨 (VM crash imminent)

**Why It Matters**:
- **Atoms are never garbage collected**
- Default limit: 1,048,576 atoms
- Crash error: `no more index entries in atom_tab (max=1048576)`
- **Unbounded atom creation = memory leak**

**Diagnostic Commands**:
```bash
# Check current atom count
iex> :erlang.system_info(:atom_count)
320456

# Check atom limit
iex> :erlang.system_info(:atom_limit)
1048576

# List recent atoms (last 100)
iex> :erlang.system_info(:atom_count) - 100
iex> Enum.map(320356..320456, &:erlang.atom_by_index/1)
[:foo, :bar, ...]  # Recently created atoms
```

**Remediation**:
1. **Immediate**: Restart application to reset atom table
2. **Investigation**: Run `mix quality.memory_safety` to find violations
3. **Prevention**: Use `String.to_existing_atom/1` with whitelists (see `Support.AtomValidator`)

### 5. Rate Limiter Token Availability

**Location**: Dashboard "Hygiene Operations" → Bottom panel "Rate Limiter Token Availability"

**What It Shows**: Available tokens in rate limiter buckets (per bucket name)

**Configuration Example**:
```elixir
Support.Scheduler.schedule_with_rate_limit(
  self(),
  :api_request,
  "api_bucket",
  1000  # Refill 1 token every 1000ms
)
```

**Saturation Indicators**:
- **Tokens = 0 for >1 minute**: Sustained overload
- **Sawtooth pattern**: Bursty traffic (normal)
- **Gradual decline**: Growing demand exceeds capacity

**Actions**:
```elixir
# Increase rate limit
Support.Scheduler.configure_rate_limit("api_bucket", %{
  rate: 20,          # 20 tokens
  interval: 1000,    # per second
  max_tokens: 50     # burst capacity
})

# Or split traffic across multiple buckets
Support.Scheduler.schedule_with_rate_limit(
  self(),
  :api_request,
  "api_bucket_#{:erlang.phash2(self(), 10)}",  # 10 buckets
  1000
)
```

---

## Interpreting Alerts

### Critical Alerts (PagerDuty + Slack + Email)

#### 1. MemorySafetyViolationDetected

**Alert**: `String.to_atom violation detected in production code`

**Severity**: 🚨 **CRITICAL** - Can crash the VM

**What Happened**:
- Static analysis found `String.to_atom(user_input)` in `lib/` directory
- This creates unbounded atoms that are never garbage collected
- Attacker can exhaust atom table by sending random strings

**Immediate Actions**:
1. **DO NOT IGNORE** - This is a critical security/stability issue
2. Check alert annotation for `file` and `line` number
3. Review the code context to confirm violation

**Investigation**:
```bash
# Run memory safety scan
mix quality.memory_safety

# Output shows violations:
# ❌ VIOLATION: apps/prismatic_web/lib/foo.ex:42
#    String.to_atom(user_input)
```

**Remediation**:
```elixir
# BEFORE (DANGEROUS):
def process_event(event_name) when is_binary(event_name) do
  String.to_atom(event_name)  # Creates unbounded atoms!
end

# AFTER (SAFE):
@valid_events ~w(user_created user_updated user_deleted)a

def process_event(event_name) when is_binary(event_name) do
  Support.AtomValidator.validate_atom(event_name, @valid_events, :user_created)
end
```

**Post-Fix**:
1. Re-run `mix quality.memory_safety` → Should show 0 violations
2. Commit fix with message: `fix: replace String.to_atom with whitelist validation`
3. Deploy immediately
4. Monitor atom table usage for 24 hours

#### 2. AtomTableNearCapacity

**Alert**: `Atom table usage >90% - VM crash imminent`

**Severity**: 🚨 **CRITICAL** - VM will crash when reaching 100%

**Immediate Actions** (in order):
1. **Page on-call SRE** (if not already paged)
2. **Check growth rate**:
   ```bash
   # In 5-minute intervals, record atom count
   watch -n 300 'iex -S mix run -e ":erlang.system_info(:atom_count) |> IO.inspect"'
   ```
3. **If growth rate >1000 atoms/minute**: Prepare for emergency restart
4. **If growth rate <100 atoms/minute**: Investigate root cause first

**Emergency Restart Procedure**:
```bash
# 1. Deploy fix (if known) to staging
# 2. Validate fix reduced atom creation
# 3. Rolling restart production (zero downtime):

# On each node:
kubectl rollout restart deployment/prismatic-web-node-1
# Wait for health check pass
kubectl rollout restart deployment/prismatic-web-node-2
# Repeat for all nodes
```

**Investigation**:
```bash
# Find recently created atoms
iex> recent_atoms = Enum.map(
...>   (:erlang.system_info(:atom_count) - 1000)..:erlang.system_info(:atom_count),
...>   &:erlang.atom_by_index/1
...> )

# Look for patterns (e.g., "user_12345", "session_a1b2c3")
iex> recent_atoms |> Enum.group_by(&(to_string(&1) |> String.split("_") |> hd()))
%{
  "user" => [:user_12345, :user_67890, ...],   # LEAK!
  "session" => [:session_a1b2, :session_c3d4, ...]  # LEAK!
}
```

**Root Causes**:
1. **Dynamic atom creation from user input**
2. **Session IDs converted to atoms** (use strings instead!)
3. **Cache keys as atoms** (use ETS with string keys)

#### 3. QualityScoreBelowThreshold

**Alert**: `Platform quality score below acceptable threshold`

**Severity**: 🚨 **CRITICAL** - Blocks releases

**What It Means**:
- Cumulative quality violations exceed acceptable threshold (score <80)
- New code changes introducing technical debt
- Multiple violation types detected

**Immediate Actions**:
1. **Check violation breakdown** in Grafana dashboard
2. **Block all merges** until score ≥95
3. **Create JIRA epic**: "Quality Cleanup Sprint"
4. **Assign violations** to team members

**Investigation**:
```bash
# Run full quality gates scan
mix quality.gates

# Output:
# ✓ Memory Safety: 0 violations
# ✗ Timing Patterns: 5 violations (Process.sleep in lib/)
# ✗ Guard Functions: 3 violations (Decimal.* in guards)
# ✗ TODO Management: 12 violations (missing ticket refs)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# ❌ QUALITY GATES: FAILED (Score: 75/100)

# Get detailed violation list
mix quality.gates --verbose > violations.txt
```

**Cleanup Workflow**:
1. **Triage violations** by file/module
2. **Assign ownership** (module maintainer fixes)
3. **Fix in batches** (5-10 violations per PR)
4. **Re-run quality gates** after each batch
5. **Track progress** daily in standup

**Typical Timeline**: 2-5 days for score 75 → 95

---

### High Severity Alerts (Slack + Email)

#### 1. ProcessSleepInProduction

**Alert**: `Process.sleep detected in lib/ directory`

**Severity**: ⚠️ **HIGH** - Performance degradation

**Why It's Bad**:
- `Process.sleep(n)` blocks the process for `n` milliseconds
- Kills throughput (max 1 request/sleep_duration per process)
- Starves schedulers (fewer processes doing real work)

**Example Impact**:
```elixir
# BAD: Blocks process for 1 second
def retry_operation do
  case external_api_call() do
    {:error, _} ->
      Process.sleep(1000)   # Process blocked!
      retry_operation()
    result -> result
  end
end

# Throughput: 1 request/second per process
# With 20 processes: 20 requests/second max
```

**Remediation**:
```elixir
# GOOD: Non-blocking with scheduler
def retry_operation(attempt \\ 1) do
  case external_api_call() do
    {:error, _} when attempt < 5 ->
      ref = Support.Scheduler.schedule_after(self(), {:retry, attempt + 1}, 1000)
      {:ok, :scheduled}
    {:error, reason} -> {:error, {:max_retries, reason}}
    result -> result
  end
end

def handle_info({:retry, attempt}, state) do
  case retry_operation(attempt) do
    {:ok, result} -> {:noreply, %{state | result: result}}
    {:error, _} -> {:noreply, state}
  end
end

# Throughput: Unlimited (non-blocking)
```

**Finding Violations**:
```bash
# Scan for Process.sleep in lib/
mix quality.timing_patterns

# Output:
# ❌ apps/prismatic_web/lib/foo.ex:42
#    Process.sleep(1000)
#
# ❌ apps/prismatic/lib/bar.ex:100
#    :timer.sleep(5000)
```

#### 2. SchedulerTickLatencyHigh

**Alert**: `Scheduler tick latency p95 >1ms`

**Severity**: ⚠️ **HIGH** - System overload

**What It Indicates**:
- Scheduler operations taking longer than expected
- Possible causes: CPU saturation, GC pressure, I/O bottlenecks

**Investigation Steps**:

**1. Check Scheduler Utilization**:
```bash
iex> :scheduler.sample()  # Enable sampling
iex> Process.sleep(10_000)
iex> :scheduler.utilization(1)
[
  {1, 0.85},   # Scheduler 1: 85% utilized
  {2, 0.92},   # Scheduler 2: 92% utilized (HIGH!)
  ...
]

# Target: <80% per scheduler
# >90%: Overloaded, consider horizontal scaling
```

**2. Check Garbage Collection**:
```bash
iex> :erlang.statistics(:garbage_collection)
{gc_count, words_reclaimed, 0}

# High GC count with low latency: Normal
# High GC count with high latency: GC pressure (tune heap sizes)
```

**3. Check Message Queue Lengths**:
```bash
iex> processes = Process.list()
iex> Enum.map(processes, fn pid ->
...>   {:message_queue_len, len} = Process.info(pid, :message_queue_len)
...>   {pid, len}
...> end) |> Enum.filter(fn {_, len} -> len > 100 end)
[
  {#PID<0.1234.0>, 5000},   # PROBLEM: Backlog of 5000 messages!
  ...
]
```

**Remediation**:
- **CPU saturation**: Scale horizontally (add nodes)
- **GC pressure**: Tune heap sizes (`+hmax`, `+hmaxk`)
- **Message queue backlog**: Add backpressure, throttle producers

---

### Warning Alerts (Slack Monitoring)

#### 1. ActiveTimersIncreasing

**Alert**: `Active timer count increasing: {{ value }}`

**Severity**: ⚠️ **WARNING** - Gradual leak

**Investigation**:
```bash
# Find processes with multiple timers
iex> Process.list()
...> |> Enum.map(fn pid ->
...>   {:registered_name, name} = Process.info(pid, :registered_name)
...>   timer_count = length(:erlang.process_info(pid, :messages))
...>   {name, timer_count}
...> end)
...> |> Enum.filter(fn {_name, count} -> count > 10 end)
[
  {MyWorker, 45},   # MyWorker has 45 active timers!
  ...
]
```

**Common Fix**:
```elixir
# Ensure timers are cancelled on terminate
def terminate(_reason, %{timer_refs: refs} = state) do
  Enum.each(refs, &Process.cancel_timer/1)
  :ok
end
```

#### 2. TodoCountExcessive

**Alert**: `TODO count exceeds platform limit`

**Severity**: ⚠️ **WARNING** - Technical debt

**Policy**: Maximum 50 TODOs platform-wide, 5 per file

**Remediation**:
```bash
# Find all TODOs
mix quality.todo_triage

# Convert to tickets
# TODO(PLAT-123): Implement rate limiting [priority:high]
# → Create JIRA ticket PLAT-123, remove comment

# Or mark as FIXME with severity
# FIXME(PLAT-456): Race condition [priority:critical, correctness]
```

---

## Troubleshooting Workflows

### Scenario 1: High Scheduler Latency

**Symptoms**:
- Dashboard shows p95 latency >1ms
- User reports of slow response times

**Diagnostic Checklist**:

```bash
# 1. Check system load
uptime
# Load average should be <number of CPU cores

# 2. Check Erlang scheduler utilization
iex> :scheduler.utilization(1)
# Should be <80% per scheduler

# 3. Check process count
iex> :erlang.system_info(:process_count)
# Should be <10,000 for most applications

# 4. Check run queue
iex> :erlang.statistics(:run_queue)
# Should be <2 × number of schedulers

# 5. Check for hot processes
iex> :recon.proc_count(:reductions, 10)
# Top 10 processes by reductions (work done)
[
  {#PID<0.1234.0>, 50000000, [registered_name: MyHotProcess]},
  ...
]
```

**Remediation**:
- **High load, low utilization**: I/O bottleneck (database, external API)
- **High utilization**: CPU-bound work, optimize algorithms or scale out
- **High process count**: Memory leak, review process lifecycle
- **Hot process**: Optimize that specific process (profiling needed)

### Scenario 2: Atom Table Growing

**Symptoms**:
- Atom count increasing over time
- No obvious `String.to_atom` violations

**Advanced Investigation**:

```bash
# 1. Track atom creation rate
# In IEx, run every 60 seconds:
initial_count = :erlang.system_info(:atom_count)
Process.sleep(60_000)
final_count = :erlang.system_info(:atom_count)
growth_rate = (final_count - initial_count) / 60
IO.puts("Growth rate: #{growth_rate} atoms/second")

# 2. Sample recent atoms
recent = Enum.map(
  (final_count - 100)..final_count,
  &:erlang.atom_by_index/1
)
IO.inspect(recent)

# 3. Look for dynamic patterns
patterns = recent
|> Enum.map(&to_string/1)
|> Enum.group_by(fn s -> s |> String.split("_") |> hd() end)
|> Enum.map(fn {prefix, atoms} -> {prefix, length(atoms)} end)
|> Enum.sort_by(fn {_, count} -> count end, :desc)
IO.inspect(patterns)

# Example output:
# [
#   {"Phoenix.LiveView.Socket", 45},   # LiveView creating unique socket atoms!
#   {"Ecto.Query", 12},
#   ...
# ]
```

**Common Culprits**:
1. **Phoenix LiveView**: Socket assigns with dynamic keys
2. **Ecto**: Dynamic query field names
3. **JSON Decoding**: `Jason.decode!(json, keys: :atoms!)`

**Fixes**:
```elixir
# BAD: LiveView with dynamic atom keys
def mount(_params, session, socket) do
  assigns = for {k, v} <- session, into: %{}, do: {String.to_atom(k), v}
  {:ok, assign(socket, assigns)}
end

# GOOD: Keep keys as strings
def mount(_params, session, socket) do
  {:ok, assign(socket, session: session)}
end

# Access with string keys:
socket.assigns.session["key"]
```

### Scenario 3: Quality Score Degradation

**Symptoms**:
- Quality score dropped from 95 to 85 over past week
- No single critical violation

**Investigation**:

```bash
# 1. Check Git history for recent changes
git log --since="1 week ago" --oneline --stat

# 2. Run quality gates with blame
mix quality.gates --verbose --blame

# Output shows who introduced each violation:
# ❌ lib/foo.ex:42 (String.to_atom) - Introduced by: alice@company.com (2025-10-18)
# ❌ lib/bar.ex:100 (Process.sleep) - Introduced by: bob@company.com (2025-10-17)

# 3. Group violations by author
mix quality.gates --verbose | grep "Introduced by" | sort | uniq -c
# 5 alice@company.com
# 3 bob@company.com
# 2 charlie@company.com
```

**Remediation**:
1. **Review with violators**: Pair programming session to fix
2. **Update PR template**: Add quality gates checklist
3. **Pre-commit hook**: Auto-run `mix quality.gates` before commit
4. **CI/CD enforcement**: Block merge if quality score <95

---

## Dashboard Navigation

### Hygiene Operations Dashboard

**Panels** (left to right, top to bottom):

1. **Scheduler Performance (p50/p95/p99)** - Time series graph
   - Shows scheduler tick latency distribution
   - Look for: Spikes correlating with deployments or load changes

2. **Active Timers** - Gauge
   - Current count of active timers
   - Look for: Gradual increase (leak) or spikes (burst traffic)

3. **Atom Validation Rate** - Time series
   - Success vs error rates for atom validation
   - Look for: High error rate (misconfigured whitelists)

4. **Atom Validation Latency Distribution** - Heatmap
   - Color-coded latency buckets over time
   - Look for: Red zones (slow validations)

5. **Rate Limiter Token Availability** - Time series
   - Tokens available per bucket over time
   - Look for: Sustained zero tokens (saturation)

### Quality Gates Dashboard

**Panels**:

1. **Quality Score** - Big number with trend
   - Current score + 7-day sparkline
   - Color: Green (≥95), Yellow (80-94), Red (<80)

2. **Violations by Type** - Pie chart
   - Distribution of violation types
   - Slice size = severity × count

3. **Violation Trend** - Stacked area chart
   - Historical view of violations over 7 days
   - Look for: Upward trend (degrading), downward (improving)

4. **Recent Violations** - Table
   - Latest 50 violations with file, line, type, context
   - Sortable by timestamp
   - Click file path to open in IDE (if configured)

---

## Common Scenarios

### Scenario: New Code Introduced Process.sleep

**Alert**: ProcessSleepInProduction
**Urgency**: High (next business day)

**Steps**:
1. Check Grafana "Recent Violations" table for file/line
2. Review code in Git:
   ```bash
   git log -p apps/prismatic_web/lib/foo.ex | grep -A5 -B5 "Process.sleep"
   ```
3. Identify author and create JIRA ticket
4. Pair with author to refactor using `Support.Scheduler`
5. Deploy fix and verify quality score improves

**Timeline**: 1-2 hours

### Scenario: Scheduler Latency Spike After Deployment

**Alert**: SchedulerTickLatencyHigh
**Urgency**: High (investigate immediately)

**Steps**:
1. Check deployment logs for timing correlation
2. Review recent commits in deployment:
   ```bash
   git log --oneline HEAD~5..HEAD
   ```
3. Look for CPU-intensive changes (complex computations, regex, JSON parsing)
4. Profile hot code paths:
   ```bash
   iex> :fprof.apply(&MyModule.slow_function/1, [args])
   iex> :fprof.profile()
   iex> :fprof.analyse()
   ```
5. Optimize hot path or rollback deployment
6. Monitor latency for 30 minutes post-fix

**Timeline**: 30-60 minutes

### Scenario: Atom Table Growing Slowly

**Alert**: None yet (proactive monitoring)
**Urgency**: Medium (investigate within week)

**Steps**:
1. Establish baseline growth rate (atoms/day):
   ```bash
   # Day 1
   iex> :erlang.system_info(:atom_count)
   320456

   # Day 2
   iex> :erlang.system_info(:atom_count)
   320612
   # Growth: 156 atoms/day (NORMAL)

   # Day 7
   iex> :erlang.system_info(:atom_count)
   322500
   # Growth: 2044 atoms/6 days = 341 atoms/day (INVESTIGATE!)
   ```

2. Sample recent atoms to find pattern (see Scenario 2 above)
3. Review code for dynamic atom creation
4. Refactor to use strings or explicit whitelists
5. Monitor for 7 days to confirm fix

**Timeline**: 1-2 days investigation, 7 days validation

---

## Escalation Procedures

### Level 1: Developer

**Scope**: Individual violations, single file/module

**Actions**:
- Fix violations in assigned code
- Run local quality gates before committing
- Review PR checklist for quality requirements

**Escalate to Level 2 if**:
- Violation requires architecture change
- Fix impacts multiple modules
- Violation is in unfamiliar code

### Level 2: Team Lead

**Scope**: Module-wide issues, team-level quality score

**Actions**:
- Triage violations across team's codebase
- Assign cleanup tasks to team members
- Coordinate cleanup sprint if needed
- Review and approve quality-related PRs

**Escalate to Level 3 if**:
- Quality score <80 for >24 hours
- Cross-team coordination needed
- Architectural debt identified

### Level 3: Engineering Manager / Platform Team

**Scope**: Platform-wide quality, critical violations

**Actions**:
- Block releases if quality score <80
- Organize all-hands cleanup efforts
- Update quality policies and enforcement
- Review CI/CD pipeline for quality gates

**Escalate to Level 4 if**:
- Quality score <60 for >24 hours
- Critical violations (atom table >95%)
- Business impact (outages, performance degradation)

### Level 4: VP Engineering / CTO

**Scope**: Executive decision-making, emergency response

**Actions**:
- Declare code freeze for cleanup
- Allocate dedicated resources (entire team)
- Approve emergency deployments / rollbacks
- Review long-term quality strategy

---

## Performance Baselines

### Scheduler Operations

| Metric | Baseline | Warning | Critical |
|--------|----------|---------|----------|
| `schedule_after` latency | 10-20μs | 50-100μs | >100μs |
| `backoff` calculation | 20-40μs | 100-200μs | >200μs |
| `rate_limit` check | 15-30μs | 50-100μs | >100μs |

### Atom Validation

| Metric | Baseline | Warning | Critical |
|--------|----------|---------|----------|
| Validation latency (whitelist ≤20) | 5-15μs | 30-50μs | >50μs |
| Validation latency (whitelist >100) | 20-40μs | 80-150μs | >150μs |
| Error rate | <1% | 1-5% | >5% |

### Quality Gates

| Metric | Baseline | Warning | Critical |
|--------|----------|---------|----------|
| Full scan time (667K LOC) | 2-4 seconds | 5-8 seconds | >10 seconds |
| Violation count | 0-5 | 6-20 | >20 |
| Quality score | 95-100 | 80-94 | <80 |

### System Health

| Metric | Baseline | Warning | Critical |
|--------|----------|---------|----------|
| Process count | 500-2000 | 2000-8000 | >8000 |
| Memory (total) | 200-800MB | 800MB-1.5GB | >1.5GB |
| Atom count | 100K-300K | 300K-700K | >700K |
| Scheduler utilization | 20-60% | 60-80% | >80% |

---

## Maintenance Tasks

### Daily Tasks

1. **Review Quality Score** (5 minutes)
   - Check Grafana dashboard
   - Verify score ≥95
   - Review any new violations

2. **Check Alert Slack Channel** (2 minutes)
   - Ensure no unacknowledged alerts
   - Review resolved alerts for trends

### Weekly Tasks

1. **Run Full Quality Scan** (10 minutes)
   ```bash
   mix quality.gates --verbose > quality_report_$(date +%Y-%m-%d).txt
   ```
   - Compare to previous week
   - Identify new violations
   - Schedule cleanup if needed

2. **Review Telemetry Metrics** (15 minutes)
   - Check 7-day trends in Grafana
   - Look for anomalies or degradation
   - Document findings in team wiki

3. **Atom Table Audit** (10 minutes)
   ```bash
   # Sample atom growth
   iex> atom_count = :erlang.system_info(:atom_count)
   iex> IO.puts("Atoms: #{atom_count} (#{atom_count / 1_048_576 * 100}% of limit)")
   ```
   - If >50%: Investigate growth patterns
   - Document top atom prefixes

### Monthly Tasks

1. **Quality Gate Tuning** (30 minutes)
   - Review alert thresholds
   - Adjust based on platform growth
   - Update baselines in documentation

2. **Dashboard Review** (30 minutes)
   - Ensure all panels rendering correctly
   - Add new metrics if needed
   - Remove obsolete panels

3. **Runbook Update** (30 minutes)
   - Update this guide with new scenarios
   - Add lessons learned from incidents
   - Review escalation procedures

### Quarterly Tasks

1. **Observability Architecture Review** (2 hours)
   - Review telemetry overhead (<1% CPU target)
   - Evaluate new metrics to add
   - Plan dashboard improvements

2. **Quality Policy Review** (2 hours)
   - Review violation thresholds (10/5/8/2 weights)
   - Update CLAUDE.md quality section
   - Train team on new policies

---

## Appendix A: Useful Commands

### Quality Gates

```bash
# Run all quality gates
mix quality.gates

# Individual scans
mix quality.memory_safety
mix quality.timing_patterns
mix quality.guard_functions
mix quality.todo_triage

# Verbose output with file locations
mix quality.gates --verbose

# Output to file
mix quality.gates > report.txt
```

### Telemetry

```elixir
# Attach custom handler
Prismatic.Telemetry.Instrumentation.attach_handler(
  "my-handler",
  [[:prismatic, :hygiene, :scheduler, :schedule_after, :stop]],
  fn _event, measurements, metadata, _config ->
    IO.inspect({measurements.duration_μs, metadata})
  end
)

# List all handlers
Prismatic.Telemetry.Instrumentation.list_handlers()

# Detach handler
Prismatic.Telemetry.Instrumentation.detach_handler("my-handler")
```

### Diagnostics

```bash
# Scheduler stats
iex> :scheduler.utilization(1)

# Memory breakdown
iex> :erlang.memory()

# Process info
iex> Process.info(pid)

# System info
iex> :erlang.system_info(:atom_count)
iex> :erlang.system_info(:process_count)
iex> :erlang.system_info(:schedulers)
```

---

## Appendix B: Alert Notification Templates

### Slack Message Template (Critical)

```
🚨 **CRITICAL ALERT**: MemorySafetyViolationDetected

**Summary**: String.to_atom violation detected in production code
**File**: apps/prismatic_web/lib/foo.ex:42
**Context**: `String.to_atom(user_input)`
**Impact**: VM crash risk - unbounded atom creation
**Runbook**: https://internal.docs/runbooks/memory-safety-violations

**Action Required**:
1. Review code at lib/foo.ex:42
2. Replace with Support.AtomValidator.validate_atom
3. Deploy fix immediately
4. Monitor atom table usage for 24h

**Assignee**: @oncall-platform
**Severity**: Critical
**Created**: 2025-10-19 14:32:15 UTC
```

### Email Template (Leadership)

```
Subject: [CRITICAL] Quality Score Below Threshold - Action Required

Team,

The Prismatic Platform quality score has dropped below the acceptable threshold:

Current Score: 72/100
Target Score: ≥95
Status: CRITICAL ❌

Violation Breakdown:
- Memory safety violations: 2 (×10 = 20 points)
- Timing violations: 5 (×5 = 25 points)
- Guard violations: 1 (×8 = 8 points)
- TODO violations: 0

Total Deduction: 53 points

Impact:
- All releases blocked until score ≥95
- Code quality degradation
- Increased technical debt

Action Plan:
1. Platform team to triage violations (today)
2. Cleanup sprint scheduled (this week)
3. Daily score reviews (until resolved)
4. Enhanced PR review process (ongoing)

Dashboard: https://grafana.internal.company.com/d/quality-gates
Runbook: https://internal.docs/runbooks/quality-score-degradation

Platform Engineering Team
```

---

**End of Observability Guide**

For questions or updates, contact: platform-team@company.com

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

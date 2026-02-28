# Orchestrator Operations Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [Deployment](#deployment)
2. [Monitoring & Observability](#monitoring--observability)
3. [Troubleshooting](#troubleshooting)
4. [Disaster Recovery](#disaster-recovery)
5. [Performance Tuning](#performance-tuning)
6. [Capacity Planning](#capacity-planning)
7. [Security](#security)
8. [Maintenance](#maintenance)

---

## Deployment

### Pre-Deployment Checklist

**Infrastructure Requirements**:
- [ ] Elixir 1.19+ runtime
- [ ] PostgreSQL 14+ (for Ecto operations)
- [ ] Redis (for PubSub backend)
- [ ] Meilisearch (for investigation storage)
- [ ] Sufficient disk space for event logs (estimate: 10MB per 1000 sessions)
- [ ] Sufficient disk space for snapshots (estimate: 5MB per 100 snapshots)

**Configuration Verification**:
```bash
# Verify Orchestrator configuration
mix run -e "IO.inspect(Application.get_all_env(:prismatic))"

# Check EventWriter storage directory
ls -lh priv/orchestrator/events/

# Check SnapshotManager storage directory
ls -lh priv/orchestrator/snapshots/

# Verify Blackboard availability
iex -S mix
> Prismatic.Orchestrator.BlackboardCoordinator.health_check()
:ok

# Verify EventWriter GenServer
> Process.whereis(Prismatic.Orchestrator.EventWriter)
#PID<0.1234.0>
```

**Deployment Steps**:

1. **Compile and verify**:
   ```bash
   # Clean build
   mix deps.get
   mix compile --warnings-as-errors --force

   # Verify all environments
   MIX_ENV=dev mix compile --warnings-as-errors
   MIX_ENV=test mix compile --warnings-as-errors
   MIX_ENV=prod mix compile --warnings-as-errors
   ```

2. **Run tests**:
   ```bash
   # Full test suite
   mix test

   # Orchestrator-specific tests
   mix test test/prismatic/orchestrator/

   # Property-based tests (if available)
   mix test --only property
   ```

3. **Create event/snapshot directories**:
   ```bash
   mkdir -p priv/orchestrator/events
   mkdir -p priv/orchestrator/snapshots

   # Set permissions (production)
   chmod 755 priv/orchestrator/events
   chmod 755 priv/orchestrator/snapshots
   ```

4. **Start application**:
   ```bash
   # Development
   iex -S mix phx.server

   # Production (with release)
   _build/prod/rel/prismatic/bin/prismatic start
   ```

5. **Verify Orchestrator health**:
   ```elixir
   # In IEx console
   request = %{
     type: "ir_analysis",
     payload: %{target: "health-check.example.com"},
     context: %{user: "system", request_id: "health-check"}
   }

   {:ok, result} = Prismatic.Orchestrator.dispatch(request)
   IO.puts("✅ Orchestrator operational")
   ```

### Environment Configuration

**Development** (`config/dev.exs`):
```elixir
config :prismatic, :orchestrator,
  event_storage_dir: "priv/orchestrator/events",
  snapshot_storage_dir: "priv/orchestrator/snapshots",
  snapshot_interval: 25,  # Events per snapshot
  enable_blackboard: true,
  enable_telemetry: true,
  stub_mode: true  # Use stub executors for IR/PVM
```

**Production** (`config/prod.exs`):
```elixir
config :prismatic, :orchestrator,
  event_storage_dir: System.get_env("ORCHESTRATOR_EVENT_DIR") || "/var/lib/prismatic/events",
  snapshot_storage_dir: System.get_env("ORCHESTRATOR_SNAPSHOT_DIR") || "/var/lib/prismatic/snapshots",
  snapshot_interval: 25,
  enable_blackboard: true,
  enable_telemetry: true,
  stub_mode: false,  # Use real IR.Engine and PVM
  max_concurrent_sessions: 100,
  event_flush_interval: 5_000  # Flush every 5s
```

### Post-Deployment Verification

```bash
# 1. Check process supervision tree
iex -S mix
> :observer.start()
# Navigate to Applications → prismatic → Processes
# Verify Orchestrator components running

# 2. Verify event log writing
> alias Prismatic.Orchestrator.EventWriter
> EventWriter.write_event(:session_started, "test-session", %{test: true})
:ok

> File.exists?("priv/orchestrator/events/session-test-session.jsonl")
true

# 3. Verify Blackboard integration
> alias Prismatic.Orchestrator.BlackboardCoordinator
> BlackboardCoordinator.create_frame(:session_started, "test-session", %{test: true})
:ok

> BlackboardCoordinator.get_frames("test-session")
{:ok, [%{frame_type: :session_started, ...}]}

# 4. Run sample orchestration
> request = %{
>   type: "ir_analysis",
>   payload: %{target: "example.com"},
>   context: %{user: "test"}
> }
> {:ok, result} = Prismatic.Orchestrator.dispatch(request)
{:ok, %{session: %Session{...}, jobs: [...], artifacts: [...]}}
```

---

## Monitoring & Observability

### Telemetry Events

**Available Events**:

```elixir
# Session lifecycle
[:prismatic, :orchestrator, :session, :started]
[:prismatic, :orchestrator, :session, :completed]
[:prismatic, :orchestrator, :session, :failed]

# Job lifecycle
[:prismatic, :orchestrator, :job, :started]
[:prismatic, :orchestrator, :job, :completed]
[:prismatic, :orchestrator, :job, :failed]

# Artifact creation
[:prismatic, :orchestrator, :artifact, :created]

# IR/PVM execution
[:prismatic, :orchestrator, :ir, :executed]
[:prismatic, :orchestrator, :pvm, :executed]

# Event logging
[:prismatic, :orchestrator, :event, :written]

# Blackboard coordination
[:prismatic, :orchestrator, :blackboard, :frame_created]

# Snapshots
[:prismatic, :orchestrator, :snapshot, :created]
```

**Metrics to Monitor**:

1. **Session Metrics**:
   - Session creation rate (sessions/min)
   - Session completion rate (sessions/min)
   - Session failure rate (%)
   - Average session duration (ms)
   - Active sessions (gauge)

2. **Job Metrics**:
   - Job execution rate (jobs/min)
   - Job success rate (%)
   - Average job duration by type (ms)
   - Job queue depth (gauge)

3. **Artifact Metrics**:
   - Artifact creation rate (artifacts/min)
   - Average artifact size (bytes)
   - Artifact type distribution

4. **Performance Metrics**:
   - IR execution time (p50, p95, p99)
   - PVM execution time (p50, p95, p99)
   - Event log write latency (ms)
   - Blackboard frame creation latency (ms)

5. **Storage Metrics**:
   - Event log disk usage (MB)
   - Snapshot disk usage (MB)
   - Event log growth rate (MB/hour)

### Telemetry Handler Setup

```elixir
# lib/prismatic/telemetry.ex
defmodule Prismatic.Telemetry do
  require Logger

  def attach_orchestrator_handlers do
    events = [
      [:prismatic, :orchestrator, :session, :completed],
      [:prismatic, :orchestrator, :job, :completed],
      [:prismatic, :orchestrator, :artifact, :created]
    ]

    :telemetry.attach_many(
      "prismatic-orchestrator-handler",
      events,
      &handle_event/4,
      nil
    )
  end

  def handle_event([:prismatic, :orchestrator, :session, :completed], measurements, metadata, _config) do
    Logger.info("Session completed",
      session_id: metadata.session_id,
      duration_ms: measurements.duration_ms,
      jobs_count: metadata.jobs_count,
      artifacts_count: metadata.artifacts_count
    )

    # Send to metrics backend (Prometheus, StatsD, etc.)
    MyMetrics.increment("orchestrator.sessions.completed")
    MyMetrics.timing("orchestrator.session.duration", measurements.duration_ms)
  end

  # ... other handlers
end
```

### Health Checks

**Orchestrator Health Endpoint**:

```elixir
# lib/prismatic_web/controllers/health_controller.ex
defmodule PrismaticWeb.HealthController do
  use PrismaticWeb, :controller

  def orchestrator(conn, _params) do
    health_status = %{
      orchestrator: check_orchestrator(),
      event_writer: check_event_writer(),
      blackboard: check_blackboard(),
      storage: check_storage()
    }

    overall_status = if all_healthy?(health_status), do: :healthy, else: :unhealthy
    http_status = if overall_status == :healthy, do: 200, else: 503

    json(conn |> put_status(http_status), %{
      status: overall_status,
      timestamp: DateTime.utc_now(),
      checks: health_status
    })
  end

  defp check_orchestrator do
    try do
      request = %{
        type: "ir_analysis",
        payload: %{target: "health-check"},
        context: %{user: "health-check"}
      }

      case Prismatic.Orchestrator.dispatch(request) do
        {:ok, _result} -> %{status: :healthy, latency_ms: 0}
        {:error, reason} -> %{status: :unhealthy, error: inspect(reason)}
      end
    rescue
      e -> %{status: :unhealthy, error: inspect(e)}
    end
  end

  defp check_event_writer do
    case Process.whereis(Prismatic.Orchestrator.EventWriter) do
      nil -> %{status: :unhealthy, error: "Process not running"}
      pid when is_pid(pid) ->
        case Process.alive?(pid) do
          true -> %{status: :healthy}
          false -> %{status: :unhealthy, error: "Process dead"}
        end
    end
  end

  defp check_blackboard do
    case Prismatic.Orchestrator.BlackboardCoordinator.health_check() do
      :ok -> %{status: :healthy}
      {:error, reason} -> %{status: :unhealthy, error: inspect(reason)}
    end
  end

  defp check_storage do
    event_dir = Application.get_env(:prismatic, :orchestrator)[:event_storage_dir]
    snapshot_dir = Application.get_env(:prismatic, :orchestrator)[:snapshot_storage_dir]

    %{
      event_storage: check_directory(event_dir),
      snapshot_storage: check_directory(snapshot_dir)
    }
  end

  defp check_directory(dir) do
    case File.stat(dir) do
      {:ok, %{type: :directory, access: :read_write}} ->
        %{status: :healthy, path: dir}
      {:ok, %{access: access}} ->
        %{status: :unhealthy, error: "Insufficient permissions: #{access}"}
      {:error, reason} ->
        %{status: :unhealthy, error: inspect(reason)}
    end
  end

  defp all_healthy?(health_status) do
    Enum.all?(health_status, fn {_key, status} ->
      case status do
        %{status: :healthy} -> true
        %{event_storage: %{status: :healthy}, snapshot_storage: %{status: :healthy}} -> true
        _ -> false
      end
    end)
  end
end
```

**Add to router**:
```elixir
# lib/prismatic_web/router.ex
get "/health/orchestrator", HealthController, :orchestrator
```

### Logging

**Structured Logging**:

```elixir
# Configure JSON logging for production
config :logger, :console,
  format: {Jason, :encode!},
  metadata: [:session_id, :job_id, :artifact_id, :request_id]

# Orchestrator logs include context
Logger.info("Session started",
  session_id: session.id,
  request_type: request.type,
  user: context.user
)
```

**Log Levels by Environment**:

- **Development**: `:debug` - All orchestration details
- **Staging**: `:info` - Session/job lifecycle events
- **Production**: `:warning` - Errors and warnings only

**Key Log Messages**:

```elixir
# Session lifecycle
"Orchestrator: Session #{session_id} started"
"Orchestrator: Session #{session_id} completed in #{duration_ms}ms"
"Orchestrator: Session #{session_id} failed: #{error}"

# Job execution
"Executing job #{job_id} (#{job_type})"
"Job #{job_id} completed in #{duration_ms}ms"
"Job #{job_id} failed: #{error}"

# IR/PVM execution
"IRExecutor: Starting IR execution for session #{session_id}"
"IRExecutor: IR execution completed in #{execution_time_ms}ms"
"PVMExecutor: Starting PVM execution for session #{session_id}"
"PVMExecutor: PVM execution completed in #{execution_time_ms}ms"

# Event logging
"EventWriter: Wrote event #{event_type} for session #{session_id}"
"EventWriter: Flushed events for session #{session_id}"

# Blackboard coordination
"BlackboardCoordinator: Created frame #{frame_type} for session #{session_id}"
```

---

## Troubleshooting

### Common Issues

#### Issue 1: EventWriter Not Writing Events

**Symptoms**:
- Event log files not created
- `get_events/1` returns empty list
- No JSONL files in `priv/orchestrator/events/`

**Diagnosis**:
```elixir
# Check EventWriter process
Process.whereis(Prismatic.Orchestrator.EventWriter)
# => nil (PROBLEM) or #PID<0.1234.0> (OK)

# Check storage directory permissions
File.stat("priv/orchestrator/events")
# => {:error, :enoent} (PROBLEM) or {:ok, %{access: :read_write}} (OK)
```

**Solutions**:

1. **Restart EventWriter**:
   ```elixir
   # If process crashed, restart via supervisor
   Supervisor.restart_child(Prismatic.Orchestrator.Supervisor, Prismatic.Orchestrator.EventWriter)
   ```

2. **Create storage directory**:
   ```bash
   mkdir -p priv/orchestrator/events
   chmod 755 priv/orchestrator/events
   ```

3. **Check disk space**:
   ```bash
   df -h priv/orchestrator/events
   # Ensure sufficient space
   ```

#### Issue 2: Blackboard Frames Not Created

**Symptoms**:
- `get_frames/1` returns empty
- Blackboard health check fails

**Diagnosis**:
```elixir
# Check Blackboard availability
Prismatic.Orchestrator.BlackboardCoordinator.health_check()
# => {:error, :blackboard_unavailable} (PROBLEM) or :ok (OK)

# Check MCP Blackboard process
Prismatic.MCP.Blackboard.ping()
# => :pong (OK) or other (PROBLEM)
```

**Solutions**:

1. **Start Blackboard**:
   ```elixir
   # Ensure MCP Blackboard started in application supervision tree
   Supervisor.which_children(Prismatic.Application)
   # Look for Prismatic.MCP.Blackboard
   ```

2. **Verify ETS table**:
   ```elixir
   :ets.info(:blackboard)
   # Should return table info
   ```

#### Issue 3: Session Execution Hangs

**Symptoms**:
- `dispatch/1` never returns
- Session stuck in `:running` status

**Diagnosis**:
```elixir
# Check active sessions
:sys.get_state(Prismatic.Orchestrator.EventWriter)
# Look at session_writers and event_counts

# Check job execution
# Look for stuck jobs via event log
{:ok, events} = EventWriter.get_events("stuck-session-id")
# Check last event type - if :job_started without :job_completed, job is stuck
```

**Solutions**:

1. **Timeout configuration**:
   ```elixir
   # Use execute_with_retry with timeout
   IRExecutor.execute_with_retry(
     payload,
     context,
     timeout_ms: 60_000  # 1 minute timeout
   )
   ```

2. **Manual job cancellation**:
   ```elixir
   # If job is stuck, mark as failed
   {:ok, cancelled_job} = Job.cancel(stuck_job)
   ```

#### Issue 4: High Memory Usage

**Symptoms**:
- Elixir VM memory > 2GB
- Frequent garbage collection

**Diagnosis**:
```elixir
# Check memory usage
:erlang.memory()

# Check ETS table sizes
:ets.info(:blackboard, :memory)

# Check process count
length(Process.list())
```

**Solutions**:

1. **Flush EventWriter buffers**:
   ```elixir
   EventWriter.flush()
   ```

2. **Clear old Blackboard frames**:
   ```elixir
   # Clear frames for completed sessions
   BlackboardCoordinator.clear_frames("old-session-id")
   ```

3. **Snapshot and truncate event logs**:
   ```bash
   # Archive old event logs
   tar -czf events-archive-$(date +%Y%m%d).tar.gz priv/orchestrator/events/*.jsonl
   rm priv/orchestrator/events/*.jsonl
   ```

---

## Disaster Recovery

### Backup Strategy

**Event Logs** (Critical - Required for replay):

```bash
# Daily backup
0 2 * * * tar -czf /backups/orchestrator-events-$(date +\%Y\%m\%d).tar.gz /var/lib/prismatic/events/

# Retention: 30 days
find /backups/orchestrator-events-*.tar.gz -mtime +30 -delete
```

**Snapshots** (Important - Faster recovery):

```bash
# Daily backup
0 3 * * * tar -czf /backups/orchestrator-snapshots-$(date +\%Y\%m\%d).tar.gz /var/lib/prismatic/snapshots/

# Retention: 7 days
find /backups/orchestrator-snapshots-*.tar.gz -mtime +7 -delete
```

### Recovery Procedures

**Scenario 1: EventWriter Crash**

1. **Detect crash**:
   ```bash
   # Monitor logs for crash
   tail -f /var/log/prismatic/app.log | grep "EventWriter"
   ```

2. **Restart EventWriter**:
   ```elixir
   # Supervisor automatically restarts
   # Verify restart
   Process.whereis(Prismatic.Orchestrator.EventWriter)
   ```

3. **Verify event continuity**:
   ```elixir
   # Check last event sequence
   {:ok, events} = EventWriter.get_events("session-id")
   last_seq = List.last(events).metadata[:seq]
   ```

**Scenario 2: Snapshot Restoration**

1. **Restore snapshot file**:
   ```bash
   cp /backups/snapshots/session-123.json priv/orchestrator/snapshots/
   ```

2. **Load snapshot**:
   ```elixir
   {:ok, state} = SnapshotManager.restore_snapshot("session-123")
   ```

3. **Resume orchestration**:
   ```elixir
   # Continue from restored state
   {:ok, result} = resume_orchestration_from_snapshot(state)
   ```

**Scenario 3: Complete Event Log Restoration**

1. **Restore event logs**:
   ```bash
   tar -xzf /backups/orchestrator-events-20251126.tar.gz -C /var/lib/prismatic/
   ```

2. **Replay events**:
   ```elixir
   defmodule EventReplayer do
     def replay_session(session_id) do
       {:ok, events} = EventWriter.get_events(session_id)

       initial_state = %{session: nil, jobs: [], artifacts: []}

       Enum.reduce(events, initial_state, fn event, state ->
         apply_event(event, state)
       end)
     end

     defp apply_event(%{metadata: %{event_type: :session_started}} = event, state) do
       # Reconstruct session from event
       %{state | session: build_session_from_event(event)}
     end

     defp apply_event(%{metadata: %{event_type: :job_completed}} = event, state) do
       # Update job status
       job_id = event.metadata[:event_data][:job_id]
       jobs = update_job(state.jobs, job_id, :completed)
       %{state | jobs: jobs}
     end

     # ... other event types
   end
   ```

---

## Performance Tuning

### Event Log Performance

**Write Buffering**:

```elixir
# Configure flush interval
config :prismatic, :orchestrator,
  event_flush_interval: 5_000  # Flush every 5 seconds
```

**Batch Writes**:

```elixir
# EventWriter uses PUEL Writer with buffering
# Adjust buffer size
config :prismatic, :error_ledger,
  buffer_size: 100  # Buffer 100 events before flush
```

### Blackboard Performance

**ETS Tuning**:

```elixir
# Configure read/write concurrency
:ets.new(:blackboard, [
  :set,
  :named_table,
  :public,
  read_concurrency: true,   # Enable concurrent reads
  write_concurrency: true   # Enable concurrent writes (Elixir 1.14+)
])
```

**Frame Cleanup**:

```elixir
# Periodically clean up old frames
defmodule FrameCleanup do
  use GenServer

  def init(_) do
    schedule_cleanup()
    {:ok, %{}}
  end

  def handle_info(:cleanup, state) do
    # Clean frames older than 1 hour
    cutoff = DateTime.add(DateTime.utc_now(), -3600, :second)

    {:ok, all_frames} = BlackboardCoordinator.get_frames("*")

    Enum.each(all_frames, fn frame ->
      if DateTime.compare(frame.created_at, cutoff) == :lt do
        BlackboardCoordinator.clear_frames(frame.session_id)
      end
    end)

    schedule_cleanup()
    {:noreply, state}
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, :timer.hours(1))
  end
end
```

### Job Execution Performance

**Parallel Job Execution** (Future Enhancement):

```elixir
# Current: Sequential execution
# Future: Parallel with dependency graph

defp execute_jobs_parallel(state) do
  # Group jobs by dependency level
  job_levels = build_dependency_levels(state.jobs)

  Enum.reduce(job_levels, state, fn level_jobs, acc_state ->
    # Execute jobs at same level in parallel
    tasks = Enum.map(level_jobs, fn job ->
      Task.async(fn -> execute_single_job(job, acc_state) end)
    end)

    results = Task.await_many(tasks, 60_000)

    # Merge results
    merge_job_results(acc_state, results)
  end)
end
```

---

## Capacity Planning

### Resource Estimates

**Single Session**:
- Memory: ~10KB session state
- Disk (events): ~50KB (typical 10-20 events)
- Disk (snapshot): ~15KB
- CPU: Minimal (<1% per session)

**100 Concurrent Sessions**:
- Memory: ~1MB session states + ~50MB ETS Blackboard = ~51MB
- Disk/hour: ~5MB events + ~1.5MB snapshots = ~6.5MB
- CPU: ~10-20% (mostly IR/PVM execution)

**1000 Concurrent Sessions**:
- Memory: ~10MB session states + ~500MB ETS Blackboard = ~510MB
- Disk/hour: ~50MB events + ~15MB snapshots = ~65MB
- CPU: ~50-80% (IR/PVM become bottleneck)

### Scaling Recommendations

**Vertical Scaling**:
- 100 sessions: 2 CPU cores, 4GB RAM, 10GB disk
- 1000 sessions: 8 CPU cores, 16GB RAM, 100GB disk
- 10000 sessions: 32 CPU cores, 64GB RAM, 1TB disk

**Horizontal Scaling** (Future):
- Distribute sessions across multiple nodes
- Shared EventWriter via distributed Mnesia
- Shared Blackboard via distributed ETS (`:ets.give_away/3`)

---

## Security

### Access Control

**API Authentication**:

```elixir
# Require authentication for dispatch
defmodule OrchestratorAuth do
  def authorize(conn, _opts) do
    case get_session(conn, :user_id) do
      nil -> conn |> send_resp(401, "Unauthorized") |> halt()
      user_id -> assign(conn, :user_id, user_id)
    end
  end
end

# In controller
plug OrchestratorAuth when action in [:dispatch]
```

**Input Validation**:

```elixir
# Validate all request inputs
defp validate_request(request) do
  with :ok <- validate_type(request.type),
       :ok <- validate_payload(request.payload),
       :ok <- sanitize_context(request.context) do
    :ok
  end
end

defp sanitize_context(context) do
  # Remove sensitive fields
  context
  |> Map.drop([:password, :api_key, :secret])
end
```

### Data Protection

**Event Log Encryption**:

```elixir
# Encrypt sensitive event data
defp encrypt_event_data(data) do
  secret = Application.get_env(:prismatic, :event_encryption_key)
  :crypto.crypto_one_time(:aes_256_gcm, secret, iv, Jason.encode!(data), true)
end
```

**Artifact Sanitization**:

```elixir
# Remove sensitive data from artifacts before storage
defp sanitize_artifact_data(data) do
  data
  |> remove_pii()
  |> remove_credentials()
  |> redact_sensitive_fields()
end
```

---

## Maintenance

### Log Rotation

```bash
# /etc/logrotate.d/prismatic-orchestrator
/var/log/prismatic/orchestrator*.log {
    daily
    rotate 30
    compress
    delaycompress
    notifempty
    missingok
    postrotate
        killall -SIGUSR1 beam.smp
    endscript
}
```

### Event Log Archival

```elixir
# Archive old event logs
defmodule EventArchiver do
  def archive_old_events(days_old \\ 30) do
    cutoff = DateTime.add(DateTime.utc_now(), -days_old * 86400, :second)

    event_dir = Application.get_env(:prismatic, :orchestrator)[:event_storage_dir]

    event_dir
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".jsonl"))
    |> Enum.each(fn filename ->
      path = Path.join(event_dir, filename)
      %{mtime: mtime} = File.stat!(path)

      if DateTime.compare(DateTime.from_unix!(mtime), cutoff) == :lt do
        archive_path = Path.join("/archives/events", filename <> ".gz")
        System.cmd("gzip", ["-c", path], into: File.stream!(archive_path))
        File.rm!(path)
      end
    end)
  end
end
```

### Performance Audits

```elixir
# Monthly performance audit
defmodule PerformanceAudit do
  def run_audit do
    %{
      avg_session_duration: calculate_avg_session_duration(),
      p95_session_duration: calculate_p95_session_duration(),
      avg_job_duration_by_type: calculate_avg_job_duration(),
      artifact_size_distribution: calculate_artifact_sizes(),
      event_log_growth_rate: calculate_event_log_growth(),
      snapshot_frequency: calculate_snapshot_frequency()
    }
  end
end
```

---

**Last Updated**: 2025-11-26
**Maintainer**: Delta Squad (Documentation & Architecture)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

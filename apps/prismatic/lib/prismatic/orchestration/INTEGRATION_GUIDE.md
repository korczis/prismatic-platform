# P0 Orchestration Skeleton - Integration Guide

**Version**: 1.0.0
**Date**: 2025-11-23
**Status**: Production-Ready ✅

## Overview

This guide shows how to integrate the P0 Orchestration Skeleton into your application workflows, from basic usage to advanced patterns.

## Table of Contents

1. [Quick Integration](#quick-integration)
2. [Application Startup](#application-startup)
3. [Common Patterns](#common-patterns)
4. [OSINT Investigation Example](#osint-investigation-example)
5. [Multi-Agent Coordination](#multi-agent-coordination)
6. [Error Handling](#error-handling)
7. [Performance Optimization](#performance-optimization)
8. [Monitoring & Telemetry](#monitoring--telemetry)
9. [Testing Integration](#testing-integration)
10. [Migration from Legacy Code](#migration-from-legacy-code)

---

## Quick Integration

### 1. Add to Application Supervisor

```elixir
# apps/prismatic/lib/prismatic/application.ex

defmodule Prismatic.Application do
  use Application

  def start(_type, _args) do
    children = [
      # ... existing children ...

      # Initialize orchestration storage
      {Task, fn ->
        Prismatic.Orchestration.Job.init_storage()
        Prismatic.Orchestration.Artifact.init_storage()
      end}
    ]

    opts = [strategy: :one_for_one, name: Prismatic.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### 2. Basic Usage Pattern

```elixir
alias Prismatic.Orchestration.{Session, Job, Artifact}

# Create session
session = %Session{
  id: "investigation-#{System.unique_integer([:positive])}",
  status: :new,
  started_at: DateTime.utc_now(),
  metadata: %{
    investigation_type: :osint,
    target: "example.com",
    priority: :high
  }
}

# Start session
{:ok, running_session} = Session.start(session)

# Enqueue jobs
{:ok, dns_job} = Job.enqueue(session.id, :dns_lookup, %{domain: "example.com"})
{:ok, whois_job} = Job.enqueue(session.id, :whois_query, %{domain: "example.com"})

# Execute jobs and emit artifacts
{:ok, running_dns} = Job.start(dns_job)

{:ok, _artifact} = Artifact.emit(
  session.id,
  dns_job.id,
  :osint_data,
  %{ip_addresses: ["93.184.216.34"], ttl: 3600},
  ["dns", "high-confidence"]
)

{:ok, _completed} = Job.complete(running_dns, %{artifacts_created: 1})

# Complete session
all_jobs = Job.list_for_session(session.id)
all_artifacts = Artifact.list_for_session(session.id)

{:ok, _final} = Session.complete(running_session, %{
  jobs_completed: length(all_jobs),
  artifacts_collected: length(all_artifacts),
  success_rate: 1.0
})
```

---

## Application Startup

### Initialize ETS Tables

The orchestration system requires ETS tables to be initialized before use. This should happen during application startup:

```elixir
# Option 1: In Application.start/2
def start(_type, _args) do
  # Initialize before supervisor starts
  Prismatic.Orchestration.Job.init_storage()
  Prismatic.Orchestration.Artifact.init_storage()

  children = [...]
  Supervisor.start_link(children, opts)
end

# Option 2: As a supervised Task
children = [
  {Task, fn ->
    Prismatic.Orchestration.Job.init_storage()
    Prismatic.Orchestration.Artifact.init_storage()
  end}
]

# Option 3: Idempotent initialization (safe to call multiple times)
defmodule MyApp.Orchestration do
  def ensure_storage do
    if :ets.whereis(:orchestration_jobs) == :undefined do
      Prismatic.Orchestration.Job.init_storage()
    end

    if :ets.whereis(:orchestration_artifacts) == :undefined do
      Prismatic.Orchestration.Artifact.init_storage()
    end
  end
end
```

### Verify Initialization

```elixir
# Check if tables exist
iex> :ets.info(:orchestration_jobs)
[...]  # Table info if exists, :undefined if not

iex> :ets.info(:orchestration_artifacts)
[...]
```

---

## Common Patterns

### Pattern 1: Single Job Execution

```elixir
defmodule MyApp.SimpleTask do
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  def execute(task_spec) do
    # Create session
    session = %Session{
      id: "task-#{System.unique_integer([:positive])}",
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: %{task_type: :simple}
    }

    with {:ok, running_session} <- Session.start(session),
         {:ok, job} <- Job.enqueue(session.id, :execute_task, task_spec),
         {:ok, running_job} <- Job.start(job),
         {:ok, result} <- do_work(task_spec),
         {:ok, _artifact} <- Artifact.emit(
           session.id,
           job.id,
           :task_result,
           result,
           ["completed"]
         ),
         {:ok, _completed_job} <- Job.complete(running_job, %{result: :success}),
         {:ok, completed_session} <- Session.complete(running_session, %{}) do
      {:ok, result}
    else
      {:error, reason} = error ->
        # Cleanup on error
        if job = Job.get(job.id) do
          Job.fail(job, %{error: reason})
        end
        error
    end
  end

  defp do_work(spec) do
    # Your actual work here
    {:ok, %{output: "processed"}}
  end
end
```

### Pattern 2: Parallel Job Execution

```elixir
defmodule MyApp.ParallelTasks do
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  def execute_parallel(tasks) do
    session = create_session()
    {:ok, running_session} = Session.start(session)

    # Enqueue all jobs
    jobs = Enum.map(tasks, fn task ->
      {:ok, job} = Job.enqueue(session.id, :parallel_task, task)
      job
    end)

    # Execute in parallel using Task.async_stream
    results = jobs
    |> Task.async_stream(&execute_job(&1, session.id), max_concurrency: 10)
    |> Enum.to_list()

    # Complete session
    Session.complete(running_session, %{
      total_jobs: length(jobs),
      successful: count_successful(results)
    })
  end

  defp execute_job(job, session_id) do
    {:ok, running_job} = Job.start(job)

    result = perform_work(job.spec)

    Artifact.emit(session_id, job.id, :result, result, [])
    Job.complete(running_job, %{})
  end
end
```

### Pattern 3: Pipeline with Dependencies

```elixir
defmodule MyApp.Pipeline do
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  def execute_pipeline(input) do
    session = create_session()
    {:ok, running_session} = Session.start(session)

    # Job 1: Fetch data
    {:ok, fetch_job} = Job.enqueue(session.id, :fetch, %{source: input})
    {:ok, running_fetch} = Job.start(fetch_job)

    data = fetch_data(input)
    Artifact.emit(session.id, fetch_job.id, :raw_data, data, ["raw"])
    {:ok, _} = Job.complete(running_fetch, %{})

    # Job 2: Process data (depends on Job 1)
    {:ok, process_job} = Job.enqueue(session.id, :process, %{input: data})
    {:ok, running_process} = Job.start(process_job)

    processed = process_data(data)
    Artifact.emit(session.id, process_job.id, :processed_data, processed, ["processed"])
    {:ok, _} = Job.complete(running_process, %{})

    # Job 3: Store results (depends on Job 2)
    {:ok, store_job} = Job.enqueue(session.id, :store, %{data: processed})
    {:ok, running_store} = Job.start(store_job)

    store_results(processed)
    Artifact.emit(session.id, store_job.id, :stored, %{status: :success}, ["final"])
    {:ok, _} = Job.complete(running_store, %{})

    # Complete session
    Session.complete(running_session, %{pipeline_success: true})
  end
end
```

---

## OSINT Investigation Example

### Complete OSINT Workflow

```elixir
defmodule Prismatic.OSINTInvestigation do
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  @doc """
  Execute complete OSINT investigation for a target.
  Returns comprehensive intelligence report.
  """
  def investigate(target, opts \\ []) do
    # Create investigation session
    session = %Session{
      id: "osint-#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}",
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: %{
        investigation_type: :osint,
        target: target,
        priority: opts[:priority] || :normal,
        investigator: opts[:investigator] || "system"
      }
    }

    {:ok, running_session} = Session.start(session)

    # Phase 1: OSINT Collection
    collection_jobs = [
      {:dns_lookup, %{domain: target, query_types: ["A", "MX", "TXT"]}},
      {:whois_query, %{domain: target, registrar_lookup: true}},
      {:ssl_cert_check, %{domain: target, port: 443}},
      {:subdomain_enum, %{domain: target, wordlist: "common"}},
      {:port_scan, %{target: target, ports: "top-1000"}},
      {:web_crawl, %{url: "https://#{target}", depth: 2}}
    ]

    collection_results = execute_collection_phase(session.id, collection_jobs)

    # Phase 2: Analysis
    analysis_jobs = [
      {:risk_assessment, %{findings: collection_results}},
      {:threat_intelligence, %{indicators: extract_indicators(collection_results)}},
      {:correlation, %{data_points: collection_results}}
    ]

    analysis_results = execute_analysis_phase(session.id, analysis_jobs)

    # Phase 3: Report Generation
    report = generate_report(session.id, collection_results, analysis_results)

    {:ok, report_job} = Job.enqueue(session.id, :report_generation, %{})
    {:ok, running_report} = Job.start(report_job)

    Artifact.emit(
      session.id,
      report_job.id,
      :investigation_report,
      report,
      ["final", "report", "high-confidence"]
    )

    Job.complete(running_report, %{report_generated: true})

    # Complete session
    all_jobs = Job.list_for_session(session.id)
    all_artifacts = Artifact.list_for_session(session.id)

    Session.complete(running_session, %{
      jobs_completed: length(all_jobs),
      artifacts_collected: length(all_artifacts),
      phases_completed: 3,
      success_rate: calculate_success_rate(all_jobs)
    })

    {:ok, report}
  end

  defp execute_collection_phase(session_id, jobs) do
    jobs
    |> Enum.map(fn {job_type, spec} ->
      {:ok, job} = Job.enqueue(session_id, job_type, spec)
      {:ok, running_job} = Job.start(job)

      # Execute OSINT collection
      result = case job_type do
        :dns_lookup -> perform_dns_lookup(spec)
        :whois_query -> perform_whois_query(spec)
        :ssl_cert_check -> check_ssl_certificate(spec)
        :subdomain_enum -> enumerate_subdomains(spec)
        :port_scan -> scan_ports(spec)
        :web_crawl -> crawl_website(spec)
      end

      # Emit artifact
      {:ok, artifact} = Artifact.emit(
        session_id,
        job.id,
        :osint_data,
        result,
        [Atom.to_string(job_type), "collection"]
      )

      Job.complete(running_job, %{artifacts_created: 1})

      {job_type, result}
    end)
  end

  defp execute_analysis_phase(session_id, jobs) do
    jobs
    |> Enum.map(fn {job_type, spec} ->
      {:ok, job} = Job.enqueue(session_id, job_type, spec)
      {:ok, running_job} = Job.start(job)

      result = case job_type do
        :risk_assessment -> assess_risk(spec)
        :threat_intelligence -> analyze_threats(spec)
        :correlation -> correlate_data(spec)
      end

      Artifact.emit(
        session_id,
        job.id,
        :analysis,
        result,
        [Atom.to_string(job_type), "analysis"]
      )

      Job.complete(running_job, %{})

      {job_type, result}
    end)
  end

  defp generate_report(session_id, collection, analysis) do
    %{
      session_id: session_id,
      generated_at: DateTime.utc_now(),
      summary: "OSINT Investigation Report",
      collection_phase: collection,
      analysis_phase: analysis,
      recommendations: generate_recommendations(collection, analysis),
      confidence_score: calculate_confidence(collection, analysis)
    }
  end

  # OSINT collection functions (implement based on your needs)
  defp perform_dns_lookup(_spec), do: %{records: []}
  defp perform_whois_query(_spec), do: %{registrar: "Example"}
  defp check_ssl_certificate(_spec), do: %{valid: true}
  defp enumerate_subdomains(_spec), do: %{subdomains: []}
  defp scan_ports(_spec), do: %{open_ports: []}
  defp crawl_website(_spec), do: %{pages: []}

  defp assess_risk(_spec), do: %{risk_level: :medium}
  defp analyze_threats(_spec), do: %{threats: []}
  defp correlate_data(_spec), do: %{correlations: []}

  defp extract_indicators(_results), do: []
  defp generate_recommendations(_collection, _analysis), do: []
  defp calculate_confidence(_collection, _analysis), do: 0.85
  defp calculate_success_rate(jobs) do
    completed = Enum.count(jobs, &(&1.status == :completed))
    completed / length(jobs)
  end
end
```

---

## Multi-Agent Coordination

### Agent-Based Orchestration

```elixir
defmodule Prismatic.AgentOrchestration do
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  @doc """
  Coordinate multiple agents to solve a complex task.
  Each agent gets a job and emits artifacts.
  """
  def coordinate_agents(task, agent_specs) do
    session = create_coordination_session(task)
    {:ok, running_session} = Session.start(session)

    # Assign jobs to agents
    agent_jobs = Enum.map(agent_specs, fn {agent_id, capabilities} ->
      {:ok, job} = Job.enqueue(
        session.id,
        :agent_task,
        %{agent_id: agent_id, capabilities: capabilities, task: task}
      )

      {agent_id, job}
    end)

    # Execute agents in parallel
    results = agent_jobs
    |> Task.async_stream(fn {agent_id, job} ->
      execute_agent(agent_id, job, session.id)
    end, max_concurrency: 5, timeout: 60_000)
    |> Enum.to_list()

    # Aggregate results
    all_artifacts = Artifact.list_for_session(session.id)
    aggregated = aggregate_agent_results(all_artifacts)

    # Create final synthesis job
    {:ok, synthesis_job} = Job.enqueue(session.id, :synthesis, %{results: aggregated})
    {:ok, running_synthesis} = Job.start(synthesis_job)

    final_result = synthesize_results(aggregated)

    Artifact.emit(
      session.id,
      synthesis_job.id,
      :final_result,
      final_result,
      ["synthesis", "final"]
    )

    Job.complete(running_synthesis, %{})
    Session.complete(running_session, %{agents_coordinated: length(agent_specs)})

    {:ok, final_result}
  end

  defp execute_agent(agent_id, job, session_id) do
    {:ok, running_job} = Job.start(job)

    # Agent execution
    result = invoke_agent(agent_id, job.spec)

    # Emit intermediate artifacts
    Artifact.emit(
      session_id,
      job.id,
      :agent_result,
      result,
      [agent_id, "intermediate"]
    )

    Job.complete(running_job, %{agent_id: agent_id})

    {agent_id, result}
  end

  defp create_coordination_session(task) do
    %Session{
      id: "coordination-#{System.unique_integer([:positive])}",
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: %{
        coordination_type: :multi_agent,
        task: task
      }
    }
  end

  defp invoke_agent(_agent_id, _spec) do
    # Your agent invocation logic
    %{status: :completed, output: "agent result"}
  end

  defp aggregate_agent_results(artifacts) do
    artifacts
    |> Enum.filter(&(&1.kind == :agent_result))
    |> Enum.map(& &1.payload)
  end

  defp synthesize_results(results) do
    %{
      combined_output: results,
      confidence: 0.9,
      synthesis_timestamp: DateTime.utc_now()
    }
  end
end
```

---

## Error Handling

### Graceful Failure Management

```elixir
defmodule Prismatic.ResilientOrchestration do
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  def execute_with_retry(task_spec, max_retries \\ 3) do
    session = create_session(task_spec)
    {:ok, running_session} = Session.start(session)

    result = execute_with_retries(session.id, task_spec, max_retries)

    case result do
      {:ok, _output} = success ->
        Session.complete(running_session, %{retries_used: max_retries - result.retries_left})
        success

      {:error, reason} ->
        Session.fail(running_session, %{
          error: reason,
          retries_exhausted: true,
          max_retries: max_retries
        })
        {:error, reason}
    end
  end

  defp execute_with_retries(session_id, task_spec, retries_left) when retries_left > 0 do
    {:ok, job} = Job.enqueue(session_id, :retriable_task, task_spec)
    {:ok, running_job} = Job.start(job)

    case perform_task(task_spec) do
      {:ok, result} = success ->
        Artifact.emit(session_id, job.id, :success, result, ["success"])
        Job.complete(running_job, %{})
        success

      {:error, reason} when retries_left > 1 ->
        # Log failure as artifact
        Artifact.emit(
          session_id,
          job.id,
          :failure_attempt,
          %{reason: reason, retries_left: retries_left - 1},
          ["failure", "retry"]
        )

        Job.fail(running_job, %{error: reason, will_retry: true})

        # Wait before retry (exponential backoff)
        Process.sleep(backoff_delay(retries_left))

        execute_with_retries(session_id, task_spec, retries_left - 1)

      {:error, reason} ->
        Artifact.emit(session_id, job.id, :final_failure, %{reason: reason}, ["failure", "final"])
        Job.fail(running_job, %{error: reason, retries_exhausted: true})
        {:error, reason}
    end
  end

  defp backoff_delay(retries_left) do
    # Exponential backoff: 1s, 2s, 4s, 8s...
    :timer.seconds(round(:math.pow(2, 4 - retries_left)))
  end

  defp perform_task(_spec) do
    # Your task logic
    if :rand.uniform() > 0.3 do
      {:ok, %{output: "success"}}
    else
      {:error, "random failure"}
    end
  end

  defp create_session(task_spec) do
    %Session{
      id: "resilient-#{System.unique_integer([:positive])}",
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: %{task: task_spec}
    }
  end
end
```

---

## Performance Optimization

### Batch Operations

```elixir
defmodule Prismatic.BatchOrchestration do
  alias Prismatic.Orchestration.{Session, Job, Artifact}

  @doc """
  Process large batches efficiently with chunking.
  """
  def process_batch(items, batch_size \\ 100) do
    session = create_batch_session(items)
    {:ok, running_session} = Session.start(session)

    # Chunk items for parallel processing
    results = items
    |> Enum.chunk_every(batch_size)
    |> Task.async_stream(fn chunk ->
      process_chunk(session.id, chunk)
    end, max_concurrency: 10, timeout: :infinity)
    |> Enum.to_list()

    total_processed = Enum.sum(Enum.map(results, fn {:ok, count} -> count end))

    Session.complete(running_session, %{
      total_items: length(items),
      batches_processed: div(length(items), batch_size) + 1,
      items_processed: total_processed
    })

    {:ok, total_processed}
  end

  defp process_chunk(session_id, chunk) do
    {:ok, job} = Job.enqueue(session_id, :batch_process, %{items: chunk})
    {:ok, running_job} = Job.start(job)

    # Process all items in chunk
    processed = Enum.map(chunk, &process_item/1)

    # Emit single artifact for entire chunk
    Artifact.emit(
      session_id,
      job.id,
      :batch_result,
      %{processed_count: length(processed), results: processed},
      ["batch"]
    )

    Job.complete(running_job, %{processed: length(processed)})

    length(processed)
  end

  defp process_item(item) do
    # Your processing logic
    item
  end

  defp create_batch_session(items) do
    %Session{
      id: "batch-#{System.unique_integer([:positive])}",
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: %{batch_size: length(items)}
    }
  end
end
```

---

## Monitoring & Telemetry

### Telemetry Handler Setup

```elixir
defmodule Prismatic.OrchestrationTelemetry do
  require Logger

  @doc """
  Attach telemetry handlers for orchestration events.
  Call this during application startup.
  """
  def attach_handlers do
    events = [
      [:prismatic, :orchestration, :session, :started],
      [:prismatic, :orchestration, :session, :completed],
      [:prismatic, :orchestration, :session, :failed],
      [:prismatic, :orchestration, :job, :enqueued],
      [:prismatic, :orchestration, :job, :completed],
      [:prismatic, :orchestration, :job, :failed],
      [:prismatic, :orchestration, :artifact, :emitted]
    ]

    :telemetry.attach_many(
      "orchestration-logger",
      events,
      &__MODULE__.handle_event/4,
      nil
    )
  end

  def handle_event([:prismatic, :orchestration, :session, :started], measurements, metadata, _config) do
    Logger.info("Session started",
      session_id: metadata.session_id,
      status: metadata.status,
      duration_ms: measurements.duration_ms
    )
  end

  def handle_event([:prismatic, :orchestration, :session, :completed], measurements, metadata, _config) do
    Logger.info("Session completed",
      session_id: metadata.session_id,
      duration_ms: measurements.duration_ms
    )
  end

  def handle_event([:prismatic, :orchestration, :job, :completed], measurements, metadata, _config) do
    Logger.info("Job completed",
      job_id: metadata.job_id,
      session_id: metadata.session_id,
      kind: metadata.kind,
      duration_ms: measurements.duration_ms
    )
  end

  def handle_event([:prismatic, :orchestration, :artifact, :emitted], measurements, metadata, _config) do
    Logger.debug("Artifact emitted",
      artifact_id: metadata.artifact_id,
      session_id: metadata.session_id,
      job_id: metadata.job_id,
      kind: metadata.kind,
      payload_size: measurements.payload_size
    )
  end

  def handle_event(_event, _measurements, _metadata, _config) do
    :ok
  end
end

# In your Application.start/2:
# Prismatic.OrchestrationTelemetry.attach_handlers()
```

---

## Testing Integration

### Integration Test Example

```elixir
defmodule MyApp.OrchestrationIntegrationTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.{Session, Job, Artifact}

  setup do
    # Ensure storage is initialized
    Job.init_storage()
    Artifact.init_storage()

    # Clean up after test
    on_exit(fn ->
      # Optional: clear ETS tables if needed
    end)

    :ok
  end

  test "complete workflow execution" do
    # Create session
    session = %Session{
      id: "test-#{System.unique_integer([:positive])}",
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: %{test: true}
    }

    # Execute workflow
    assert {:ok, running_session} = Session.start(session)
    assert running_session.status == :running

    # Enqueue job
    assert {:ok, job} = Job.enqueue(session.id, :test_task, %{data: "test"})
    assert job.status == :pending

    # Start job
    assert {:ok, running_job} = Job.start(job)
    assert running_job.status == :running

    # Emit artifact
    assert {:ok, artifact} = Artifact.emit(
      session.id,
      job.id,
      :test_result,
      %{output: "success"},
      ["test"]
    )

    # Complete job
    assert {:ok, completed_job} = Job.complete(running_job, %{})
    assert completed_job.status == :completed

    # Verify artifacts
    artifacts = Artifact.list_for_session(session.id)
    assert length(artifacts) == 1
    assert hd(artifacts).kind == :test_result

    # Complete session
    assert {:ok, completed_session} = Session.complete(running_session, %{})
    assert completed_session.status == :completed
    assert completed_session.finished_at != nil
  end
end
```

---

## Migration from Legacy Code

### Gradual Migration Strategy

```elixir
defmodule Prismatic.LegacyMigration do
  @moduledoc """
  Helper functions for migrating legacy code to use orchestration.
  Allows gradual migration without breaking existing functionality.
  """

  alias Prismatic.Orchestration.{Session, Job, Artifact}

  @doc """
  Wrap legacy function with orchestration tracking.
  """
  def wrap_legacy(function, opts \\ []) do
    if opts[:use_orchestration] do
      with_orchestration(function, opts)
    else
      # Fallback to direct execution
      function.()
    end
  end

  defp with_orchestration(function, opts) do
    session = create_migration_session(opts)
    {:ok, running_session} = Session.start(session)

    {:ok, job} = Job.enqueue(session.id, :legacy_function, %{})
    {:ok, running_job} = Job.start(job)

    try do
      result = function.()

      Artifact.emit(session.id, job.id, :legacy_result, result, ["legacy"])
      Job.complete(running_job, %{})
      Session.complete(running_session, %{})

      {:ok, result}
    rescue
      error ->
        Job.fail(running_job, %{error: Exception.message(error)})
        Session.fail(running_session, %{error: Exception.message(error)})
        {:error, error}
    end
  end

  defp create_migration_session(opts) do
    %Session{
      id: "legacy-#{System.unique_integer([:positive])}",
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: Map.merge(%{migration: true}, opts[:metadata] || %{})
    }
  end
end

# Usage:
# LegacyMigration.wrap_legacy(fn -> my_old_function() end, use_orchestration: true)
```

---

## Best Practices

### 1. Always Initialize Storage

```elixir
# Application startup
Job.init_storage()
Artifact.init_storage()
```

### 2. Use Unique Session IDs

```elixir
# Good: Unique ID
session_id = "investigation-#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

# Also good: With timestamp
session_id = "#{task_type}-#{System.unique_integer([:positive])}"

# Avoid: Predictable IDs
session_id = "session-1"  # May conflict!
```

### 3. Handle Errors Gracefully

```elixir
with {:ok, session} <- Session.start(session),
     {:ok, job} <- Job.enqueue(session.id, :task, spec),
     {:ok, result} <- execute_task(spec) do
  {:ok, result}
else
  {:error, reason} = error ->
    Logger.error("Task failed: #{inspect(reason)}")
    error
end
```

### 4. Clean Up Resources

```elixir
# After session completion, optionally clean up artifacts
completed_session_ids = get_completed_sessions()

Enum.each(completed_session_ids, fn session_id ->
  Artifact.clear_session_artifacts(session_id)
end)
```

### 5. Use Meaningful Metadata

```elixir
# Good: Descriptive metadata
metadata: %{
  investigation_type: :osint,
  target: "example.com",
  priority: :high,
  investigator: "analyst-123",
  source: "api",
  timestamp: DateTime.utc_now()
}

# Avoid: Empty or generic metadata
metadata: %{data: "stuff"}
```

---

## Troubleshooting

### Storage Not Initialized

**Problem**: `ArgumentError: argument error` when calling `Job.enqueue/3`

**Solution**:
```elixir
# Check if tables exist
:ets.info(:orchestration_jobs)  # Should return table info, not :undefined

# Initialize if needed
Job.init_storage()
Artifact.init_storage()
```

### Session Not Found

**Problem**: `{:error, :session_not_found}` when enqueueing job

**Solution**:
```elixir
# Ensure session was started and persisted
{:ok, session} = Session.start(session)

# Verify session exists
{:ok, loaded} = Session.load(session.id)
```

### Performance Issues

**Problem**: Slow queries when listing artifacts

**Solution**:
```elixir
# Use filtering to reduce result set
artifacts = Artifact.list(session_id, [
  kind: :specific_type,
  limit: 100,
  since: one_hour_ago()
])

# Consider batching for large datasets
```

---

## Additional Resources

- **API Reference**: `README.md`
- **Test Examples**: `test/prismatic/orchestration/*_test.exs`
- **Demo Scenarios**: `lib/prismatic/orchestration_demo.ex`
- **Complete Documentation**: `.claude/P0_ORCHESTRATION_COMPLETE.md`

---

**Version**: 1.0.0
**Last Updated**: 2025-11-23
**Status**: Production-Ready ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

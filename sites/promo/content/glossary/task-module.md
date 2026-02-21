+++
title = "Task Module"
weight = 39
[extra]
category = "technology"
description = "Elixir abstraction for spawning and awaiting asynchronous computations"
related_terms = ["genserver", "otp", "supervision-tree", "process-isolation", "beam", "supervisor"]
+++

## Definition and Overview

The Task module in Elixir provides a structured abstraction for executing code asynchronously within supervised or unsupervised processes. Tasks are short-lived processes designed for one-off computations that produce a result, contrasting with GenServer processes that maintain long-running state. The module offers two primary patterns: `Task.async/1` paired with `Task.await/1` for structured concurrency with timeout protection, and `Task.Supervisor` for integrating asynchronous work into OTP supervision trees with automatic cleanup on failure.

The fundamental insight behind the Task module is that many computational problems benefit from concurrent execution but do not require the persistent state management that GenServer provides. Fetching data from multiple external APIs, running parallel analysis checks, computing independent transformations on a dataset -- these operations need concurrency but not statefulness. Tasks fill this niche by providing lightweight, supervised processes that execute a function and return a result, then terminate cleanly.

Tasks in Elixir are built on BEAM processes, inheriting all the benefits of BEAM's process model: complete memory isolation between tasks, preemptive scheduling that prevents any single task from monopolizing CPU, and crash isolation that ensures a failing task does not corrupt other tasks or the calling process. A crashing task is detected through process linking or monitoring, and its supervisor handles cleanup without affecting sibling tasks.

The `Task.async_stream/3` function deserves special attention because it combines parallel execution with backpressure -- a critical capability for processing large collections without overwhelming system resources. Unlike naive parallel mapping, `async_stream` limits concurrent execution to a configurable `max_concurrency`, ensuring that the system processes work at a sustainable rate regardless of input size.

Within the Prismatic Platform, the Task module is the primary mechanism for parallelizing independent operations across all 90 umbrella applications. From EASM asset discovery to quality gate execution to agent coordination, Tasks provide the concurrency primitive that enables the platform to process complex multi-step operations efficiently while maintaining OTP supervision guarantees.

## Technical Deep Dive

### Task.async/await Pattern

The basic async/await pattern creates a linked process that executes a function and returns the result:

```elixir
defmodule PrismaticPerimeter.AssetDiscovery do
  @moduledoc """
  Concurrent asset discovery using Task.async/await.
  Parallelizes independent discovery operations.
  """

  @type discovery_result :: %{
    dns_records: [map()],
    certificates: [map()],
    subdomains: [String.t()],
    cloud_resources: [map()]
  }

  @spec discover(String.t()) :: {:ok, discovery_result()} | {:error, term()}
  def discover(domain) do
    # Launch all discovery tasks concurrently
    dns_task = Task.async(fn -> discover_dns(domain) end)
    cert_task = Task.async(fn -> discover_certificates(domain) end)
    subdomain_task = Task.async(fn -> discover_subdomains(domain) end)
    cloud_task = Task.async(fn -> discover_cloud_resources(domain) end)

    # Await all results with timeout
    result = %{
      dns_records: Task.await(dns_task, 30_000),
      certificates: Task.await(cert_task, 30_000),
      subdomains: Task.await(subdomain_task, 60_000),
      cloud_resources: Task.await(cloud_task, 45_000)
    }

    {:ok, result}
  rescue
    e in [Task.Error] ->
      {:error, {:discovery_failed, Exception.message(e)}}
  end

  defp discover_dns(domain) do
    # DNS lookup implementation
    # If this crashes, the linked Task process crashes,
    # which propagates to the caller via Task.await
    PrismaticPerimeter.DNS.lookup(domain, [:a, :aaaa, :mx, :txt, :cname])
  end
end
```

### Task.Supervisor for Fault-Tolerant Execution

`Task.Supervisor` provides supervised task execution where crashes are isolated:

```elixir
defmodule PrismaticAgents.TaskCoordinator do
  @moduledoc """
  Coordinates parallel agent tasks using Task.Supervisor.
  Provides fault-tolerant execution with crash isolation.
  """

  @task_supervisor PrismaticAgents.TaskSupervisor

  @spec fan_out([{module(), map()}]) :: [result()]
  def fan_out(agent_tasks) do
    agent_tasks
    |> Enum.map(fn {agent, params} ->
      Task.Supervisor.async_nolink(@task_supervisor, fn ->
        agent.execute(params)
      end)
    end)
    |> Enum.map(fn task ->
      case Task.yield(task, 30_000) || Task.shutdown(task) do
        {:ok, result} -> {:ok, result}
        {:exit, reason} -> {:error, {:task_crashed, reason}}
        nil -> {:error, :timeout}
      end
    end)
  end

  @spec fire_and_forget(module(), map()) :: {:ok, pid()}
  def fire_and_forget(agent, params) do
    Task.Supervisor.start_child(@task_supervisor, fn ->
      agent.execute(params)
    end)
  end
end
```

### Task.async_stream for Bounded Parallelism

`async_stream` provides backpressure-controlled parallel processing:

```elixir
defmodule PrismaticPerimeter.BulkScanner do
  @moduledoc """
  Bulk scanning using Task.async_stream for bounded parallelism.
  Processes large domain lists without overwhelming resources.
  """

  @type scan_result :: %{
    domain: String.t(),
    status: :scanned | :error | :timeout,
    findings: [map()],
    duration_ms: non_neg_integer()
  }

  @spec scan_domains([String.t()], keyword()) :: [scan_result()]
  def scan_domains(domains, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 10)
    timeout = Keyword.get(opts, :timeout, 60_000)

    domains
    |> Task.async_stream(
      fn domain ->
        start = System.monotonic_time(:millisecond)
        result = scan_single_domain(domain)
        duration = System.monotonic_time(:millisecond) - start

        %{
          domain: domain,
          status: elem(result, 0),
          findings: extract_findings(result),
          duration_ms: duration
        }
      end,
      max_concurrency: max_concurrency,
      timeout: timeout,
      on_timeout: :kill_task,
      ordered: false
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, reason} -> %{domain: "unknown", status: :error, findings: [], duration_ms: 0}
    end)
  end

  defp scan_single_domain(domain) do
    with {:ok, dns} <- PrismaticPerimeter.DNS.lookup(domain),
         {:ok, ports} <- PrismaticPerimeter.PortScanner.scan(domain),
         {:ok, tls} <- PrismaticPerimeter.TLS.check(domain) do
      {:scanned, %{dns: dns, ports: ports, tls: tls}}
    else
      {:error, reason} -> {:error, reason}
    end
  end
end
```

### Task.yield vs Task.await

The distinction between `yield` and `await` is important for fault tolerance:

```elixir
defmodule Prismatic.TaskPatterns do
  @moduledoc """
  Demonstrates yield vs await patterns for different
  fault tolerance requirements.
  """

  @doc """
  await: Crashes the caller if the task crashes or times out.
  Use when the result is mandatory and failure should propagate.
  """
  @spec mandatory_result(fun()) :: term()
  def mandatory_result(fun) do
    task = Task.async(fun)
    Task.await(task, 10_000)
    # If task crashes -> caller crashes
    # If timeout -> caller raises Task.Error
  end

  @doc """
  yield + shutdown: Returns nil on timeout, allows graceful handling.
  Use when the result is optional or fallback behavior exists.
  """
  @spec optional_result(fun(), term()) :: term()
  def optional_result(fun, default) do
    task = Task.async(fun)

    case Task.yield(task, 5_000) do
      {:ok, result} -> result
      {:exit, _reason} -> default
      nil ->
        Task.shutdown(task, :brutal_kill)
        default
    end
  end

  @doc """
  async_nolink: Task crash does not propagate to caller.
  Use under Task.Supervisor for isolated execution.
  """
  @spec isolated_result(fun()) :: {:ok, term()} | {:error, term()}
  def isolated_result(fun) do
    task = Task.Supervisor.async_nolink(Prismatic.TaskSupervisor, fun)

    case Task.yield(task, 10_000) || Task.shutdown(task) do
      {:ok, result} -> {:ok, result}
      {:exit, reason} -> {:error, {:task_failed, reason}}
      nil -> {:error, :timeout}
    end
  end
end
```

## Architecture and Implementation

### Task Supervision in the Platform

The Prismatic Platform maintains dedicated Task.Supervisors for different operational domains:

```
PrismaticSupervisor (root)
    |
    +-- PrismaticAgents.TaskSupervisor
    |       +-- Agent coordination tasks
    |       +-- Cross-agent communication
    |
    +-- PrismaticPerimeter.TaskSupervisor
    |       +-- Asset discovery tasks
    |       +-- Bulk scanning tasks
    |       +-- Rating calculation tasks
    |
    +-- PrismaticSafety.TaskSupervisor
    |       +-- Quality gate checks
    |       +-- Static analysis tasks
    |       +-- Regression detection tasks
    |
    +-- PrismaticWeb.TaskSupervisor
            +-- Background data loading
            +-- LiveView async operations
```

### Task vs GenServer Selection Guide

| Criterion | Task | GenServer |
|-----------|------|-----------|
| Lifetime | Short (seconds to minutes) | Long (application lifetime) |
| State | No persistent state | Maintains state across calls |
| Result | Returns a value | Responds to messages |
| Restart | Typically `:temporary` | Typically `:permanent` |
| Concurrency | One-shot parallel execution | Serialized message processing |
| Use case | Parallel computation, fan-out | State management, coordination |

### Quality Gate Parallel Execution

The quality gates system demonstrates a real-world Task pattern:

```elixir
defmodule PrismaticSafety.QualityGates.ParallelRunner do
  @moduledoc """
  Runs quality gate checks in parallel using Task.async_stream.
  Independent checks execute concurrently for faster feedback.
  """

  @gates [
    {:compilation, PrismaticSafety.Gates.Compilation, 30_000},
    {:credo, PrismaticSafety.Gates.Credo, 60_000},
    {:dialyzer, PrismaticSafety.Gates.Dialyzer, 120_000},
    {:tests, PrismaticSafety.Gates.Tests, 300_000},
    {:typespec, PrismaticSafety.Gates.TypespecCoverage, 30_000}
  ]

  @spec run_all() :: %{atom() => gate_result()}
  def run_all do
    @gates
    |> Task.async_stream(
      fn {name, module, timeout} ->
        start = System.monotonic_time(:millisecond)
        result = module.check()
        duration = System.monotonic_time(:millisecond) - start

        :telemetry.execute(
          [:prismatic, :quality_gates, :check],
          %{duration_ms: duration},
          %{gate: name, result: result.status}
        )

        {name, Map.put(result, :duration_ms, duration)}
      end,
      max_concurrency: System.schedulers_online(),
      timeout: 300_000,
      ordered: false
    )
    |> Enum.reduce(%{}, fn {:ok, {name, result}}, acc ->
      Map.put(acc, name, result)
    end)
  end
end
```

## Usage in Prismatic Platform

### Common Task Patterns

```elixir
# Parallel data fetching
tasks = Enum.map(urls, fn url ->
  Task.async(fn -> HTTPClient.get(url) end)
end)
results = Task.await_many(tasks, 30_000)

# Supervised fire-and-forget
Task.Supervisor.start_child(PrismaticAgents.TaskSupervisor, fn ->
  PrismaticAgents.EventProcessor.process(event)
end)

# Bounded parallel processing
domains
|> Task.async_stream(&scan/1, max_concurrency: 10, timeout: 60_000)
|> Stream.filter(fn {:ok, result} -> result.status == :vulnerable end)
|> Enum.to_list()
```

### Supervision Tree Configuration

```elixir
defmodule MyApp.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Named Task.Supervisor for the application
      {Task.Supervisor, name: MyApp.TaskSupervisor},
      # Other children that may use the supervisor
      MyApp.Coordinator
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

## Best Practices

1. **Always use Task.Supervisor for production code**. Bare `Task.async` links the task to the caller, meaning task crashes propagate to the caller. `Task.Supervisor.async_nolink` isolates crashes, enabling graceful error handling.

2. **Set explicit timeouts on all Task.await calls**. The default timeout is 5 seconds, which is appropriate for fast operations but will cause unexpected failures for longer-running tasks. Always specify the timeout explicitly based on expected operation duration.

3. **Use Task.async_stream for collection processing**. Processing a list of items in parallel should use `async_stream` with `max_concurrency` rather than spawning unbounded tasks with `Enum.map + Task.async`. Unbounded parallelism can exhaust system resources.

4. **Prefer yield/shutdown over await for optional results**. When a task result is nice-to-have but not essential, use `Task.yield` with a fallback rather than `Task.await` which crashes on timeout.

5. **Use ordered: false when result order does not matter**. `Task.async_stream` defaults to ordered results, which adds latency as fast tasks wait for slow ones. Setting `ordered: false` returns results as they complete.

## Common Pitfalls

- **Spawning tasks without supervision**: `Task.start/1` spawns unsupervised processes that can become orphans on caller crash. Always use `Task.Supervisor` for production code.

- **Ignoring timeout configuration**: The default 5-second timeout catches many developers off guard. External API calls, database queries, and file operations often exceed 5 seconds.

- **Unbounded parallelism with Task.async**: Spawning thousands of tasks with `Enum.map(&Task.async/1)` can exhaust BEAM schedulers and memory. Use `async_stream` with `max_concurrency` for large collections.

- **Using Task for long-lived processes**: Tasks are designed for short-lived computations. Processes that run indefinitely should use GenServer with proper supervision and state management.

- **Not handling the {:exit, reason} case in yield**: `Task.yield` can return `{:exit, reason}` if the task crashes. Ignoring this case leads to unhandled crashes and confusing error messages.

## Related Concepts

- [GenServer](@/glossary/genserver.md) -- Long-running stateful process, complementary to short-lived tasks
- [OTP](@/glossary/otp.md) -- Framework providing Task and supervision infrastructure
- [Supervision Tree](@/glossary/supervision-tree.md) -- Process hierarchy managing task lifecycles
- [Process Isolation](@/glossary/process-isolation.md) -- BEAM isolation model underlying task safety
- [BEAM](@/glossary/beam.md) -- Virtual machine providing lightweight process primitives
- [Supervisor](@/glossary/supervisor.md) -- Parent process managing task process lifecycles
- [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) -- Runtime process management for on-demand tasks

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
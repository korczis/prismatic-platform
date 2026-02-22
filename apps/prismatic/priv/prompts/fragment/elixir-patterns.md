+++
title = "Elixir/OTP Patterns for Prismatic Storage"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/elixir-patterns.md"
provider = "any"
variables = ["customization_notes", "integration_target", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 6035
use_cases = ["Code snippet integration", "Reusable component", "Elixir module generation", "Test pattern reference"]
related_prompts = ["development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "typography-ux-patterns", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Composable Elixir and OTP patterns specifically tailored for the Prismatic Storage platform,
ensuring consistent, fault-tolerant, and performant code across all applications.

## Purpose

Provide standardized Elixir/OTP patterns that maintain consistency with the Prismatic Storage
architecture while leveraging the full power of the BEAM virtual machine for concurrent,
fault-tolerant systems.

## Application Structure Patterns

### Umbrella Application Structure

```elixir
# Root mix.exs for umbrella application
defmodule Prismatic.MixProject do
  use Mix.Project

  def project do
    [
      apps_path: \"apps\",
      version: \"0.1.0\",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        \"coveralls.detail\": :test,
        \"coveralls.post\": :test,
        \"coveralls.html\": :test
      ]
    ]
  end

  defp deps do
    [
      {:ex_doc, \"~> 0.27\", only: :dev, runtime: false},
      {:excoveralls, \"~> 0.10\", only: :test},
      {:credo, \"~> 1.6\", only: [:dev, :test], runtime: false},
      {:dialyxir, \"~> 1.0\", only: [:dev], runtime: false}
    ]
  end

  defp aliases do
    [
      \"test\": [\"test --cover\"],
      \"precommit\": [\"format\", \"credo --strict\", \"dialyzer\", \"test\"]
    ]
  end
end
```

### Application Supervision Tree

```elixir
defmodule PrismaticStorage.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Registry for adapter processes
      {Registry, keys: :unique, name: PrismaticStorage.Registry},
      
      # Storage adapter supervisor
      {DynamicSupervisor, name: PrismaticStorage.AdapterSupervisor, strategy: :one_for_one},
      
      # Telemetry and metrics collection
      PrismaticStorage.Telemetry,
      PrismaticStorage.Analytics,
      
      # Configuration manager
      PrismaticStorage.ConfigManager,
      
      # Health check coordinator
      PrismaticStorage.HealthCheck.Coordinator
    ]

    opts = [strategy: :one_for_one, name: PrismaticStorage.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

## GenServer Patterns

### Adapter GenServer with State Management

```elixir
defmodule PrismaticStorage.Adapters.GenericAdapter do
  use GenServer
  require Logger

  @type state :: %{
    config: map(),
    connection: term(),
    health_status: :healthy | :degraded | :unhealthy,
    metrics: map(),
    last_health_check: DateTime.t()
  }

  # Client API
  def start_link(opts) do
    adapter_name = Keyword.fetch!(opts, :name)
    config = Keyword.fetch!(opts, :config)
    
    GenServer.start_link(__MODULE__, %{name: adapter_name, config: config}, 
      name: via_tuple(adapter_name))
  end

  def get(adapter_name, key, opts \\\\ []) do
    GenServer.call(via_tuple(adapter_name), {:get, key, opts})
  end

  def put(adapter_name, key, value, opts \\\\ []) do
    GenServer.call(via_tuple(adapter_name), {:put, key, value, opts})
  end

  def health_check(adapter_name) do
    GenServer.call(via_tuple(adapter_name), :health_check)
  end

  # Server Callbacks
  @impl true
  def init(%{name: name, config: config}) do
    Process.flag(:trap_exit, true)
    
    # Schedule periodic health checks
    schedule_health_check()
    
    state = %{
      name: name,
      config: config,
      connection: nil,
      health_status: :healthy,
      metrics: %{operations: 0, errors: 0, last_operation: nil},
      last_health_check: DateTime.utc_now()
    }
    
    # Establish connection asynchronously
    send(self(), :connect)
    
    {:ok, state}
  end

  @impl true
  def handle_call({:get, key, opts}, _from, state) do
    start_time = System.monotonic_time()
    
    result = with_telemetry(state.name, :get, key, fn ->
      perform_get(state.connection, key, opts)
    end)
    
    new_state = update_metrics(state, :get, result, start_time)
    
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:put, key, value, opts}, _from, state) do
    start_time = System.monotonic_time()
    
    result = with_telemetry(state.name, :put, key, fn ->
      perform_put(state.connection, key, value, opts)
    end)
    
    new_state = update_metrics(state, :put, result, start_time)
    
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    health_result = perform_health_check(state.connection)
    new_state = %{state | 
      health_status: health_result.status,
      last_health_check: DateTime.utc_now()
    }
    
    {:reply, health_result, new_state}
  end

  @impl true
  def handle_info(:connect, state) do
    case establish_connection(state.config) do
      {:ok, connection} ->
        Logger.info(\"Adapter #{state.name} connected successfully\")
        {:noreply, %{state | connection: connection, health_status: :healthy}}
      
      {:error, reason} ->
        Logger.error(\"Adapter #{state.name} connection failed: #{inspect(reason)}\")
        schedule_reconnect()
        {:noreply, %{state | health_status: :unhealthy}}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    health_result = perform_health_check(state.connection)
    new_state = %{state | 
      health_status: health_result.status,
      last_health_check: DateTime.utc_now()
    }
    
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info(\"Adapter #{state.name} terminating: #{inspect(reason)}\")
    cleanup_connection(state.connection)
    :ok
  end

  # Private Functions
  defp via_tuple(name) do
    {:via, Registry, {PrismaticStorage.Registry, {__MODULE__, name}}}
  end

  defp with_telemetry(adapter_name, operation, key, fun) do
    :telemetry.execute([:prismatic_storage, :operation, :start], %{}, %{
      adapter: adapter_name,
      operation: operation,
      key: key
    })
    
    start_time = System.monotonic_time()
    
    try do
      result = fun.()
      
      :telemetry.execute([:prismatic_storage, :operation, :stop], %{
        duration: System.monotonic_time() - start_time
      }, %{
        adapter: adapter_name,
        operation: operation,
        result: :success
      })
      
      result
    rescue
      error ->
        :telemetry.execute([:prismatic_storage, :operation, :exception], %{
          duration: System.monotonic_time() - start_time
        }, %{
          adapter: adapter_name,
          operation: operation,
          error: error
        })
        
        {:error, error}
    end
  end

  defp update_metrics(state, operation, result, start_time) do
    duration = System.monotonic_time() - start_time
    
    new_metrics = state.metrics
    |> Map.update(:operations, 1, &(&1 + 1))
    |> Map.update(:errors, 0, fn errors ->
      case result do
        {:error, _} -> errors + 1
        _ -> errors
      end
    end)
    |> Map.put(:last_operation, %{
      type: operation,
      duration: duration,
      timestamp: DateTime.utc_now(),
      result: elem(result, 0)
    })
    
    %{state | metrics: new_metrics}
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 30_000)  # 30 seconds
  end

  defp schedule_reconnect do
    Process.send_after(self(), :connect, 5_000)  # 5 seconds
  end

  # Adapter-specific implementations (to be overridden)
  defp establish_connection(_config), do: {:error, :not_implemented}
  defp perform_get(_conn, _key, _opts), do: {:error, :not_implemented}
  defp perform_put(_conn, _key, _value, _opts), do: {:error, :not_implemented}
  defp perform_health_check(_conn), do: %{status: :unknown}
  defp cleanup_connection(_conn), do: :ok
end
```

## Supervisor Patterns

### Dynamic Adapter Supervisor

```elixir
defmodule PrismaticStorage.AdapterSupervisor do
  use DynamicSupervisor
  require Logger

  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  def start_adapter(adapter_name, adapter_module, config) do
    child_spec = {
      adapter_module,
      name: adapter_name,
      config: config
    }
    
    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} ->
        Logger.info(\"Started adapter #{adapter_name} with PID #{inspect(pid)}\")
        {:ok, pid}
      
      {:error, {:already_started, pid}} ->
        Logger.info(\"Adapter #{adapter_name} already running with PID #{inspect(pid)}\")
        {:ok, pid}
      
      {:error, reason} ->
        Logger.error(\"Failed to start adapter #{adapter_name}: #{inspect(reason)}\")
        {:error, reason}
    end
  end

  def stop_adapter(adapter_name) do
    case Registry.lookup(PrismaticStorage.Registry, {PrismaticStorage.Adapters.GenericAdapter, adapter_name}) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)
      
      [] ->
        {:error, :not_found}
    end
  end

  def list_adapters do
    DynamicSupervisor.which_children(__MODULE__)
    |> Enum.map(fn {_id, pid, _type, _modules} ->
      Registry.keys(PrismaticStorage.Registry, pid)
      |> List.first()
    end)
    |> Enum.reject(&is_nil/1)
  end

  @impl true
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end
end
```

## Task and Async Patterns

### Async Operation with Timeout

```elixir
defmodule PrismaticStorage.AsyncOperations do
  @default_timeout 30_000

  def parallel_get(adapters, key, opts \\\\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    
    adapters
    |> Enum.map(fn adapter_name ->
      Task.async(fn ->
        {adapter_name, PrismaticStorage.get(adapter_name, key, opts)}
      end)
    end)
    |> Task.await_many(timeout)
    |> Enum.into(%{})
  end

  def batch_put(adapter_name, items, opts \\\\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)
    max_concurrency = Keyword.get(opts, :max_concurrency, 10)
    
    items
    |> Enum.chunk_every(batch_size)
    |> Task.async_stream(
      fn batch -> process_batch(adapter_name, batch, opts) end,
      max_concurrency: max_concurrency,
      timeout: @default_timeout
    )
    |> Enum.reduce({:ok, []}, &merge_batch_results/2)
  end

  defp process_batch(adapter_name, batch, opts) do
    Enum.map(batch, fn {key, value} ->
      {key, PrismaticStorage.put(adapter_name, key, value, opts)}
    end)
  end

  defp merge_batch_results({:ok, batch_results}, {:ok, acc}) do
    {:ok, acc ++ batch_results}
  end
  
  defp merge_batch_results({:exit, reason}, _acc) do
    {:error, {:batch_timeout, reason}}
  end
end
```

## Stream Processing Patterns

### GenStage Producer/Consumer

```elixir
defmodule PrismaticStorage.StreamProducer do
  use GenStage
  require Logger

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts)
  end

  def init(opts) do
    adapter_name = Keyword.fetch!(opts, :adapter)
    filter = Keyword.get(opts, :filter, %{})
    batch_size = Keyword.get(opts, :batch_size, 50)
    
    state = %{
      adapter: adapter_name,
      filter: filter,
      batch_size: batch_size,
      cursor: nil,
      demand: 0
    }
    
    {:producer, state}
  end

  def handle_demand(demand, state) when demand > 0 do
    fetch_and_emit(state.demand + demand, state)
  end

  defp fetch_and_emit(demand, state) when demand > 0 do
    batch_size = min(demand, state.batch_size)
    
    case fetch_batch(state.adapter, state.filter, state.cursor, batch_size) do
      {:ok, items, next_cursor} when length(items) > 0 ->
        new_state = %{state | cursor: next_cursor, demand: demand - length(items)}
        {:noreply, items, new_state}
      
      {:ok, [], _cursor} ->
        # No more items, stop the producer
        {:stop, :normal, state}
      
      {:error, reason} ->
        Logger.error(\"Stream producer error: #{inspect(reason)}\")
        {:stop, reason, state}
    end
  end

  defp fetch_and_emit(demand, state) do
    {:noreply, [], %{state | demand: demand}}
  end

  defp fetch_batch(adapter, filter, cursor, batch_size) do
    opts = [limit: batch_size, cursor: cursor]
    
    case PrismaticStorage.list(adapter, filter, opts) do
      {:ok, items} ->
        next_cursor = extract_next_cursor(items)
        {:ok, items, next_cursor}
      
      error ->
        error
    end
  end

  defp extract_next_cursor([]), do: nil
  defp extract_next_cursor(items), do: List.last(items) |> Map.get(:id)
end

defmodule PrismaticStorage.StreamConsumer do
  use GenStage
  require Logger

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts)
  end

  def init(opts) do
    subscribe_to = Keyword.fetch!(opts, :subscribe_to)
    processor_fun = Keyword.fetch!(opts, :processor)
    
    state = %{
      processor: processor_fun,
      processed_count: 0
    }
    
    {:consumer, state, subscribe_to: subscribe_to}
  end

  def handle_events(events, _from, state) do
    processed_events = Enum.map(events, state.processor)
    
    new_count = state.processed_count + length(events)
    
    if rem(new_count, 1000) == 0 do
      Logger.info(\"Processed #{new_count} items\")
    end
    
    {:noreply, [], %{state | processed_count: new_count}}
  end
end
```

## Error Handling Patterns

### Circuit Breaker Pattern

```elixir
defmodule PrismaticStorage.CircuitBreaker do
  use GenServer
  require Logger

  @type state :: :closed | :open | :half_open
  @type circuit_state :: %{
    state: state(),
    failure_count: non_neg_integer(),
    last_failure_time: DateTime.t() | nil,
    failure_threshold: non_neg_integer(),
    recovery_timeout: non_neg_integer()
  }

  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(name))
  end

  def call(circuit_name, fun, timeout \\\\ 5000) do
    GenServer.call(via_tuple(circuit_name), {:call, fun}, timeout)
  end

  def init(opts) do
    state = %{
      state: :closed,
      failure_count: 0,
      last_failure_time: nil,
      failure_threshold: Keyword.get(opts, :failure_threshold, 5),
      recovery_timeout: Keyword.get(opts, :recovery_timeout, 60_000)
    }
    
    {:ok, state}
  end

  def handle_call({:call, fun}, _from, circuit_state) do
    case should_allow_request?(circuit_state) do
      true ->
        case execute_request(fun) do
          {:ok, result} ->
            new_state = handle_success(circuit_state)
            {:reply, {:ok, result}, new_state}
          
          {:error, reason} ->
            new_state = handle_failure(circuit_state)
            {:reply, {:error, reason}, new_state}
        end
      
      false ->
        {:reply, {:error, :circuit_breaker_open}, circuit_state}
    end
  end

  defp should_allow_request?(%{state: :closed}), do: true
  defp should_allow_request?(%{state: :open, last_failure_time: last_failure, recovery_timeout: timeout}) do
    DateTime.diff(DateTime.utc_now(), last_failure, :millisecond) >= timeout
  end
  defp should_allow_request?(%{state: :half_open}), do: true

  defp execute_request(fun) do
    try do
      result = fun.()
      {:ok, result}
    rescue
      error -> {:error, error}
    catch
      :exit, reason -> {:error, {:exit, reason}}
      :throw, value -> {:error, {:throw, value}}
    end
  end

  defp handle_success(%{state: :half_open} = state) do
    Logger.info(\"Circuit breaker recovered\")
    %{state | state: :closed, failure_count: 0, last_failure_time: nil}
  end
  
  defp handle_success(state), do: state

  defp handle_failure(%{failure_count: count, failure_threshold: threshold} = state) 
    when count + 1 >= threshold do
    Logger.warn(\"Circuit breaker opened after #{count + 1} failures\")
    %{state | 
      state: :open, 
      failure_count: count + 1, 
      last_failure_time: DateTime.utc_now()
    }
  end
  
  defp handle_failure(state) do
    %{state | failure_count: state.failure_count + 1}
  end

  defp via_tuple(name) do
    {:via, Registry, {PrismaticStorage.Registry, {__MODULE__, name}}}
  end
end
```

## Configuration Patterns

### Runtime Configuration

```elixir
defmodule PrismaticStorage.Config do
  @moduledoc \"\"\"
  Configuration management for Prismatic Storage adapters.
  Supports environment-based configuration with runtime updates.
  \"\"\"

  def get_adapter_config(adapter_name) do
    base_config = Application.get_env(:prismatic_storage, :adapters, %{})
    adapter_config = Map.get(base_config, adapter_name, %{})
    
    adapter_config
    |> resolve_runtime_config()
    |> validate_adapter_config(adapter_name)
  end

  def update_adapter_config(adapter_name, new_config) do
    current_config = Application.get_env(:prismatic_storage, :adapters, %{})
    updated_config = Map.put(current_config, adapter_name, new_config)
    
    Application.put_env(:prismatic_storage, :adapters, updated_config)
    
    # Notify running adapter of config change
    notify_adapter_config_change(adapter_name, new_config)
  end

  defp resolve_runtime_config(config) when is_map(config) do
    config
    |> Enum.map(fn {key, value} -> {key, resolve_value(value)} end)
    |> Enum.into(%{})
  end

  defp resolve_value({:system, env_var}), do: System.get_env(env_var)
  defp resolve_value({:system, env_var, default}), do: System.get_env(env_var, default)
  defp resolve_value(value), do: value

  defp validate_adapter_config(config, adapter_name) do
    case get_config_schema(adapter_name) do
      {:ok, schema} ->
        validate_against_schema(config, schema)
      
      {:error, :no_schema} ->
        {:ok, config}
    end
  end

  defp get_config_schema(adapter_name) do
    # Look up schema from adapter module
    case adapter_module(adapter_name) do
      {:ok, module} when is_atom(module) ->
        if function_exported?(module, :config_schema, 0) do
          {:ok, module.config_schema()}
        else
          {:error, :no_schema}
        end
      
      _ ->
        {:error, :no_schema}
    end
  end

  defp adapter_module(adapter_name) do
    # Registry lookup or configuration-based module resolution
    {:ok, Module.concat([PrismaticStorage.Adapters, Macro.camelize(to_string(adapter_name))])}
  end

  defp validate_against_schema(config, schema) do
    # Implement schema validation (could use libraries like ExJsonSchema)
    {:ok, config}
  end

  defp notify_adapter_config_change(adapter_name, new_config) do
    case Registry.lookup(PrismaticStorage.Registry, {PrismaticStorage.Adapters.GenericAdapter, adapter_name}) do
      [{pid, _}] ->
        send(pid, {:config_updated, new_config})
      
      [] ->
        :ok  # Adapter not running
    end
  end
end
```

## Testing Patterns

### Integration Test Helpers

```elixir
defmodule PrismaticStorage.TestHelpers do
  @moduledoc \"\"\"
  Test helpers for Prismatic Storage testing.
  Provides utilities for setting up test adapters and validating behavior.
  \"\"\"

  def start_test_adapter(adapter_name, adapter_module, config \\\\ %{}) do
    test_config = Map.merge(%{
      pool_size: 1,
      timeout: 1000
    }, config)
    
    {:ok, _pid} = PrismaticStorage.AdapterSupervisor.start_adapter(
      adapter_name, 
      adapter_module, 
      test_config
    )
    
    # Wait for adapter to be ready
    wait_for_adapter_ready(adapter_name)
    
    on_exit(fn ->
      PrismaticStorage.AdapterSupervisor.stop_adapter(adapter_name)
    end)
    
    adapter_name
  end

  def wait_for_adapter_ready(adapter_name, timeout \\\\ 5000) do
    start_time = System.monotonic_time(:millisecond)
    
    wait_loop = fn wait_loop ->
      case PrismaticStorage.health_check(adapter_name) do
        {:ok, %{status: :healthy}} ->
          :ok
        
        _ ->
          if System.monotonic_time(:millisecond) - start_time > timeout do
            raise \"Adapter #{adapter_name} not ready within #{timeout}ms\"
          else
            Process.sleep(100)
            wait_loop.(wait_loop)
          end
      end
    end
    
    wait_loop.(wait_loop)
  end

  def assert_operation_telemetry(adapter_name, operation, fun) do
    test_pid = self()
    
    handler_id = :test_telemetry_handler
    
    :telemetry.attach(handler_id, [:prismatic_storage, :operation, :stop], fn
      [:prismatic_storage, :operation, :stop], 
      %{duration: duration}, 
      %{adapter: ^adapter_name, operation: ^operation, result: result}, 
      _config ->
        send(test_pid, {:telemetry_event, operation, result, duration})
    end, nil)
    
    try do
      result = fun.()
      
      assert_receive {:telemetry_event, ^operation, :success, duration}
      assert is_integer(duration)
      assert duration > 0
      
      result
    after
      :telemetry.detach(handler_id)
    end
  end

  def generate_test_data(count \\\\ 100) do
    1..count
    |> Enum.map(fn i ->
      {\"key_#{i}\", %{
        id: i,
        value: \"test_value_#{i}\",
        metadata: %{created_at: DateTime.utc_now()}
      }}
    end)
  end
end
```

## Best Practices

### Supervision Strategy

1. **Use appropriate restart strategies**: `:one_for_one` for independent processes
1. **Implement graceful shutdown**: Handle `:EXIT` signals properly
1. **Monitor resource usage**: Track memory and process counts
1. **Use Registry for process discovery**: Avoid direct PID management

### Concurrency Patterns

1. **Avoid shared mutable state**: Use message passing and immutable data
1. **Use Task.async_stream for parallel processing**: Handle backpressure properly
1. **Implement proper timeouts**: Prevent indefinite blocking
1. **Use GenStage for backpressure-aware streaming**: Handle large datasets efficiently

### Error Handling

1. **Let it crash philosophy**: Design for recovery rather than prevention
1. **Use tagged tuples**: `{:ok, result}` and `{:error, reason}` patterns
1. **Implement circuit breakers**: Protect against cascading failures
1. **Log appropriately**: Use structured logging with context

### Performance Optimization

1. **Use ETS for caching**: Efficient in-memory storage
1. **Implement connection pooling**: Manage expensive resources
1. **Profile with `:observer`**: Identify bottlenecks and memory usage
1. **Use telemetry for monitoring**: Track performance metrics

## Anti-Patterns

### Avoid These Mistakes

```elixir
# DON'T: Use GenServer for CPU-intensive work
genserver_heavy_computation()

# DO: Use Task or spawn for CPU work
Task.async(fn -> heavy_computation() end)

# DON'T: Block in GenServer callbacks
def handle_call(:slow_operation, _from, state) do
  result = expensive_database_query()  # Blocks other calls
  {:reply, result, state}
end

# DO: Use async operations
def handle_call(:slow_operation, from, state) do
  Task.start(fn ->
    result = expensive_database_query()
    GenServer.reply(from, result)
  end)
  {:noreply, state}
end

# DON'T: Ignore supervision tree design
Supervisor.start_link(children, strategy: :one_for_all)  # May restart unrelated processes

# DO: Choose appropriate strategy
Supervisor.start_link(children, strategy: :one_for_one)  # Restart only failed process
```

## Integration

These Elixir patterns integrate with:

- **Phoenix LiveView**: For real-time web interfaces
- **Telemetry System**: For monitoring and metrics
- **Prismatic Storage Traits**: For consistent adapter interfaces
- **Database Connections**: For efficient resource management
- **External APIs**: For robust external service integration

Use these patterns to build robust, scalable, and maintainable Elixir applications that leverage the
full power of the BEAM virtual machine while maintaining consistency with the Prismatic Storage
architecture.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

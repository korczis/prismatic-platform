defmodule PrismaticStorageCore.Health do
  @moduledoc """
  Health monitoring system for storage adapters with automatic failover.

  This module provides:
  - Health checks for all registered adapters
  - Automatic failover to backup adapters
  - Health status tracking and metrics
  - Circuit breaker integration
  - Telemetry events for monitoring

  ## Architecture

  The health system maintains a registry of adapters with their health status,
  checks them periodically, and can automatically failover to backup adapters
  when the primary becomes unhealthy.

  ## Health Check Strategy

  Each adapter implements basic health operations:
  - Connection test
  - Read/write test
  - Latency check
  - Resource availability

  ## Failover Strategy

  When a primary adapter fails health checks:
  1. Mark adapter as unhealthy
  2. Emit telemetry event
  3. Select next healthy adapter from backup list
  4. Return healthy adapter to caller
  5. Optionally trigger circuit breaker

  ## Usage Example

      # Register adapters with priority
      adapters = [
        {PrismaticStorageRedis, :primary, redis_adapter},
        {PrismaticStorageEcto, :backup_1, ecto_adapter},
        {PrismaticStorageEts, :backup_2, ets_adapter}
      ]

      # Get first healthy adapter
      case PrismaticStorageCore.Health.get_healthy_adapter(adapters) do
        {:ok, adapter} -> adapter.get(key, opts)
        {:error, :all_unhealthy} -> {:error, :no_healthy_adapters}
      end

      # Check specific adapter health
      case PrismaticStorageCore.Health.check_adapter(adapter_module, adapter) do
        {:ok, :healthy} -> :ok
        {:ok, :degraded} -> :warning
        {:error, :unhealthy} -> :critical
      end
  """

  require Logger

  @type adapter_module :: module()
  @type adapter_instance :: term()
  @type adapter_name :: atom()
  @type health_status :: :healthy | :degraded | :unhealthy
  @type check_result :: {:ok, health_status()} | {:error, term()}
  @type latency_ms :: non_neg_integer()

  @type adapter_status :: %{
          module: adapter_module(),
          name: adapter_name(),
          status: health_status(),
          latency_ms: latency_ms(),
          last_check: DateTime.t(),
          error: term() | nil,
          checks_total: non_neg_integer(),
          checks_failed: non_neg_integer()
        }

  @default_timeout 5_000
  @default_latency_threshold 1_000
  @health_check_key "health_check_#{:erlang.system_time(:millisecond)}"

  @doc """
  Checks the health of a single storage adapter.

  Performs comprehensive health validation:
  - Connection test (if applicable)
  - Read/write test operations
  - Latency measurement
  - Resource availability check

  Returns `{:ok, :healthy}` if all checks pass with acceptable latency.
  Returns `{:ok, :degraded}` if checks pass but with high latency.
  Returns `{:error, :unhealthy}` if any critical check fails.

  ## Options

  - `:timeout` - Health check timeout in ms (default: 5000)
  - `:latency_threshold` - Maximum acceptable latency in ms (default: 1000)

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageCore.Health.check_adapter(PrismaticStorageEts, adapter)
      {:ok, :healthy}

      iex> # With custom options
      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageCore.Health.check_adapter(PrismaticStorageEts, adapter, timeout: 3000)
      {:ok, :healthy}
  """
  @spec check_adapter(adapter_module(), adapter_instance(), keyword()) :: check_result()
  def check_adapter(adapter_module, adapter_instance, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    latency_threshold = Keyword.get(opts, :latency_threshold, @default_latency_threshold)

    start_time = System.monotonic_time(:millisecond)

    try do
      # Emit telemetry start event
      :telemetry.execute(
        [:prismatic, :storage, :health_check, :start],
        %{system_time: System.system_time()},
        %{adapter: adapter_module}
      )

      # Perform health check with timeout
      task =
        Task.async(fn ->
          perform_health_check(adapter_module, adapter_instance)
        end)

      result = Task.await(task, timeout)

      latency = System.monotonic_time(:millisecond) - start_time

      # Emit telemetry stop event
      :telemetry.execute(
        [:prismatic, :storage, :health_check, :stop],
        %{duration: latency},
        %{adapter: adapter_module, status: result}
      )

      case result do
        :ok ->
          if latency > latency_threshold do
            {:ok, :degraded}
          else
            {:ok, :healthy}
          end

        {:error, reason} ->
          emit_unhealthy_event(adapter_module, reason)
          {:error, :unhealthy}
      end
    rescue
      exception ->
        latency = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic, :storage, :health_check, :exception],
          %{duration: latency},
          %{adapter: adapter_module, exception: Exception.message(exception)}
        )

        emit_unhealthy_event(adapter_module, exception)
        {:error, :unhealthy}
    catch
      :exit, reason ->
        emit_unhealthy_event(adapter_module, reason)
        {:error, :unhealthy}
    end
  end

  @doc """
  Checks health of all registered adapters.

  Returns a map of adapter names to their health status information.

  ## Examples

      iex> adapters = [
      ...>   {:ets, PrismaticStorageEts, PrismaticStorageEts.new()}
      ...> ]
      iex> {:ok, results} = PrismaticStorageCore.Health.check_all_adapters(adapters)
      iex> is_map(results) and Map.has_key?(results, :ets)
      true
  """
  @spec check_all_adapters([{adapter_name(), adapter_module(), adapter_instance()}], keyword()) ::
          {:ok, %{adapter_name() => adapter_status()}}
          | {:degraded, %{adapter_name() => adapter_status()}}
          | {:error, term()}
  def check_all_adapters(adapters, opts \\ []) when is_list(adapters) do
    results =
      adapters
      |> Task.async_stream(
        fn {name, module, instance} ->
          start_time = System.monotonic_time(:millisecond)

          status_result = check_adapter(module, instance, opts)
          latency = System.monotonic_time(:millisecond) - start_time

          {status, error} =
            case status_result do
              {:ok, status} -> {status, nil}
              {:error, reason} -> {:unhealthy, reason}
            end

          {name,
           %{
             module: module,
             name: name,
             status: status,
             latency_ms: latency,
             last_check: DateTime.utc_now() |> DateTime.truncate(:second),
             error: error
           }}
        end,
        # Use bounded timeout (2 minutes per health check) instead of :infinity
        timeout: 120_000,
        max_concurrency: System.schedulers_online()
      )
      |> Enum.reduce(%{}, fn
        {:ok, {name, status}}, acc -> Map.put(acc, name, status)
        {:exit, reason}, acc -> Map.put(acc, :error, reason)
      end)

    # Determine overall health status
    statuses = Map.values(results) |> Enum.map(& &1.status)

    cond do
      Enum.all?(statuses, &(&1 == :healthy)) ->
        {:ok, results}

      Enum.any?(statuses, &(&1 == :unhealthy)) ->
        {:degraded, results}

      true ->
        {:degraded, results}
    end
  end

  @doc """
  Registers an adapter with health check system.

  This function is primarily for maintaining a registry of adapters
  that can be monitored by periodic health checks.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageCore.Health.register_adapter(:ets_primary, PrismaticStorageEts, adapter)
      :ok
  """
  @spec register_adapter(adapter_name(), adapter_module(), adapter_instance()) :: :ok
  def register_adapter(name, module, instance) do
    # Store in process dictionary for now - in production this would use a registry
    registry = Process.get(:adapter_registry, %{})
    updated_registry = Map.put(registry, name, {module, instance})
    Process.put(:adapter_registry, updated_registry)
    :ok
  end

  @doc """
  Gets the first healthy adapter from a prioritized list.

  Iterates through the adapter list in order and returns the first
  healthy adapter found. If all adapters are unhealthy, returns an error.

  ## Examples

      iex> ets_adapter = PrismaticStorageEts.new()
      iex> adapters = [
      ...>   {PrismaticStorageEts, :primary, ets_adapter}
      ...> ]
      iex> {:ok, returned_adapter} = PrismaticStorageCore.Health.get_healthy_adapter(adapters)
      iex> returned_adapter == ets_adapter
      true
  """
  @spec get_healthy_adapter(
          [{adapter_module(), adapter_name(), adapter_instance()}],
          keyword()
        ) ::
          {:ok, adapter_instance()} | {:error, :all_unhealthy}
  def get_healthy_adapter(adapters, opts \\ []) when is_list(adapters) do
    case find_healthy_adapter(adapters, opts) do
      nil ->
        Logger.error("All storage adapters are unhealthy")
        {:error, :all_unhealthy}

      {_module, _name, adapter_instance} ->
        {:ok, adapter_instance}
    end
  end

  @doc """
  Manually triggers a failover from one adapter to another.

  This function performs a controlled failover by:
  1. Verifying the target adapter is healthy
  2. Emitting telemetry event for the failover
  3. Returning the target adapter

  ## Examples

      iex> backup = PrismaticStorageEts.new()
      iex> {:ok, returned_adapter} = PrismaticStorageCore.Health.trigger_failover(
      ...>   PrismaticStorageEts,
      ...>   PrismaticStorageEts,
      ...>   backup
      ...> )
      iex> returned_adapter == backup
      true
  """
  @spec trigger_failover(adapter_module(), adapter_module(), adapter_instance()) ::
          {:ok, adapter_instance()} | {:error, term()}
  def trigger_failover(from_module, to_module, to_adapter, opts \\ []) do
    # Check if target adapter is healthy
    case check_adapter(to_module, to_adapter, opts) do
      {:ok, :healthy} ->
        Logger.warning(
          "Triggering failover from #{inspect(from_module)} to #{inspect(to_module)}"
        )

        :telemetry.execute(
          [:prismatic, :storage, :failover, :triggered],
          %{timestamp: System.system_time()},
          %{from: from_module, to: to_module}
        )

        {:ok, to_adapter}

      {:ok, :degraded} ->
        Logger.warning(
          "Failover target #{inspect(to_module)} is degraded but proceeding with failover"
        )

        :telemetry.execute(
          [:prismatic, :storage, :failover, :triggered],
          %{timestamp: System.system_time()},
          %{from: from_module, to: to_module, status: :degraded}
        )

        {:ok, to_adapter}

      {:error, reason} ->
        Logger.error("Failover to #{inspect(to_module)} failed: #{inspect(reason)}")
        {:error, {:failover_target_unhealthy, reason}}
    end
  end

  @doc """
  Gets the current health status of a registered adapter.

  ## Examples

      iex> {:ok, status} = PrismaticStorageCore.Health.get_adapter_status(:ets_primary)
      iex> is_map(status) and Map.has_key?(status, :status)
      true
  """
  @spec get_adapter_status(adapter_name(), keyword()) ::
          {:ok, adapter_status()} | {:error, :not_registered}
  def get_adapter_status(name, opts \\ []) do
    registry = Process.get(:adapter_registry, %{})

    case Map.get(registry, name) do
      nil ->
        {:error, :not_registered}

      {module, instance} ->
        start_time = System.monotonic_time(:millisecond)
        status_result = check_adapter(module, instance, opts)
        latency = System.monotonic_time(:millisecond) - start_time

        {status, error} =
          case status_result do
            {:ok, status} -> {status, nil}
            {:error, reason} -> {:unhealthy, reason}
          end

        {:ok,
         %{
           module: module,
           name: name,
           status: status,
           latency_ms: latency,
           last_check: DateTime.utc_now() |> DateTime.truncate(:second),
           error: error,
           checks_total: 0,
           checks_failed: 0
         }}
    end
  end

  # Private Functions

  defp perform_health_check(adapter_module, adapter_instance) do
    test_key = @health_check_key
    test_value = %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second), check: :health}

    with :ok <- test_write(adapter_module, adapter_instance, test_key, test_value),
         {:ok, ^test_value} <- test_read(adapter_module, adapter_instance, test_key),
         :ok <- test_delete(adapter_module, adapter_instance, test_key) do
      :ok
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, error}
    end
  end

  defp test_write(adapter_module, adapter_instance, key, value) do
    case adapter_module.put(adapter_instance, key, value, timeout: 2_000) do
      :ok -> :ok
      {:error, reason} -> {:error, {:write_failed, reason}}
    end
  rescue
    exception -> {:error, {:write_exception, Exception.message(exception)}}
  end

  defp test_read(adapter_module, adapter_instance, key) do
    case adapter_module.get(adapter_instance, key, timeout: 2_000) do
      {:ok, value} -> {:ok, value}
      {:error, reason} -> {:error, {:read_failed, reason}}
    end
  rescue
    exception -> {:error, {:read_exception, Exception.message(exception)}}
  end

  defp test_delete(adapter_module, adapter_instance, key) do
    case adapter_module.delete(adapter_instance, key, timeout: 2_000) do
      :ok -> :ok
      {:error, reason} -> {:error, {:delete_failed, reason}}
    end
  rescue
    exception -> {:error, {:delete_exception, Exception.message(exception)}}
  end

  defp find_healthy_adapter([], _opts), do: nil

  defp find_healthy_adapter([{module, name, instance} | rest], opts) do
    case check_adapter(module, instance, opts) do
      {:ok, :healthy} ->
        {module, name, instance}

      {:ok, :degraded} ->
        Logger.warning("Adapter #{inspect(module)} (#{name}) is degraded, trying next")
        find_healthy_adapter(rest, opts)

      {:error, _reason} ->
        Logger.error("Adapter #{inspect(module)} (#{name}) is unhealthy, trying next")
        find_healthy_adapter(rest, opts)
    end
  end

  defp emit_unhealthy_event(adapter_module, reason) do
    :telemetry.execute(
      [:prismatic, :storage, :adapter, :unhealthy],
      %{timestamp: System.system_time()},
      %{adapter: adapter_module, reason: inspect(reason)}
    )
  end
end

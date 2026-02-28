defmodule PrismaticStorage.Router do
  @moduledoc """
  Router for coordinating operations across multiple storage adapters.

  This module provides utilities for executing operations across multiple
  adapters, handling failures, and implementing various coordination patterns.

  ## Examples

      # Execute operation on all adapters
      PrismaticStorage.Router.execute_on_all([:cache, :database], :put, ["key", "value"])

      # Execute until first success
      PrismaticStorage.Router.execute_until_success([:cache, :database], :get, ["key"])

  ## Doctests

      iex> defmodule MockAdapter do
      ...>   defstruct [:name, :data]
      ...>   def new(name), do: %__MODULE__{name: name, data: %{}}
      ...>   def get(%__MODULE__{data: data}, key), do: Map.get(data, key, {:error, :not_found})
      ...>   def put(%__MODULE__{data: data} = adapter, key, value) do
      ...>     %{adapter | data: Map.put(data, key, value)}
      ...>     :ok
      ...>   end
      ...> end
      iex> adapter1 = MockAdapter.new("adapter1")
      iex> adapter2 = MockAdapter.new("adapter2")
      iex> PrismaticStorage.Registry.register(:mock1, adapter1)
      iex> PrismaticStorage.Registry.register(:mock2, adapter2)
      iex> {:ok, results} = PrismaticStorage.Router.execute_on_all([:mock1, :mock2], :put, ["key", "value"])
      iex> length(results)
      2

  """

  alias PrismaticStorage.Registry

  @type adapter_name :: atom()
  @type operation :: atom()
  @type args :: [term()]
  @type result :: term()
  @type error :: term()

  @doc """
  Executes an operation on all specified adapters.

  Returns `{:ok, results}` where results is a list of `{adapter_name, result}` tuples,
  or `{:error, reason}` if any adapter is not found.

  ## Examples

      iex> PrismaticStorage.Router.execute_on_all([:cache, :database], :put, ["key", "value"])
      {:ok, [cache: :ok, database: :ok]}

      iex> PrismaticStorage.Router.execute_on_all([:cache, :nonexistent], :put, ["key", "value"])
      {:error, {:adapter_not_found, :nonexistent}}

  """
  @spec execute_on_all([adapter_name()], operation(), args()) ::
          {:ok, [{adapter_name(), result()}]} | {:error, error()}
  @spec execute_on_all(term(), term(), term()) :: term()
  def execute_on_all(adapter_names, operation, args) do
    results =
      adapter_names
      |> Enum.map(fn name ->
        case Registry.get_adapter(name) do
          {:ok, adapter} ->
            result = apply(adapter.__struct__, operation, [adapter | args])
            {name, result}

          {:error, :adapter_not_found} ->
            throw({:error, {:adapter_not_found, name}})
        end
      end)

    {:ok, results}
  catch
    {:error, reason} -> {:error, reason}
  end

  @doc """
  Executes an operation on adapters until one succeeds.

  Returns the first successful result, or `{:error, :all_failed}` if all fail.

  ## Examples

      iex> # Assuming cache has the key but database doesn't
      iex> PrismaticStorage.Router.execute_until_success([:cache, :database], :get, ["key"])
      {:ok, "value"}  # Found in cache

      iex> PrismaticStorage.Router.execute_until_success([:cache, :database], :get, ["nonexistent"])
      {:error, :not_found}  # Not found in any adapter

  """
  @spec execute_until_success([adapter_name()], operation(), args()) ::
          {:ok, result()} | {:error, error()}
  @spec execute_until_success(term(), term(), term()) :: term()
  def execute_until_success(adapter_names, operation, args) do
    execute_until_success_impl(adapter_names, operation, args, [])
  end

  @doc """
  Executes an operation in parallel on all specified adapters.

  Uses `Task.async_stream/3` to execute operations concurrently.

  ## Examples

      iex> PrismaticStorage.Router.execute_parallel([:cache, :database], :put, ["key", "value"])
      {:ok, [cache: :ok, database: :ok]}

  """
  @spec execute_parallel([adapter_name()], operation(), args(), keyword()) ::
          {:ok, [{adapter_name(), result()}]} | {:error, error()}
  @spec execute_parallel(term(), term(), term(), term()) :: term()
  def execute_parallel(adapter_names, operation, args, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online())

    try do
      results =
        adapter_names
        |> Task.async_stream(
          fn name ->
            case Registry.get_adapter(name) do
              {:ok, adapter} ->
                result = apply(adapter.__struct__, operation, [adapter | args])
                {name, result}

              {:error, :adapter_not_found} ->
                {name, {:error, :adapter_not_found}}
            end
          end,
          timeout: timeout,
          max_concurrency: max_concurrency
        )
        |> Enum.map(fn
          {:ok, result} -> result
          {:exit, reason} -> {:error, {:task_exit, reason}}
        end)

      {:ok, results}
    rescue
      error -> {:error, {:execution_error, error}}
    end
  end

  @doc """
  Executes an operation with retry logic on failure.

  ## Options

  - `:max_retries` - Maximum number of retry attempts (default: 3)
  - `:retry_delay` - Base delay between retries in milliseconds (default: 100)
  - `:backoff_factor` - Exponential backoff multiplier (default: 2)

  ## Examples

      iex> PrismaticStorage.Router.execute_with_retry(:unstable_adapter, :get, ["key"], max_retries: 2)
      {:ok, "value"}  # Succeeded on retry

  """
  @spec execute_with_retry(adapter_name(), operation(), args(), keyword()) ::
          {:ok, result()} | {:error, error()}
  @spec execute_with_retry(term(), term(), term(), term()) :: term()
  def execute_with_retry(adapter_name, operation, args, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    retry_delay = Keyword.get(opts, :retry_delay, 100)
    backoff_factor = Keyword.get(opts, :backoff_factor, 2)

    execute_with_retry_impl(
      adapter_name,
      operation,
      args,
      0,
      max_retries,
      retry_delay,
      backoff_factor
    )
  end

  @doc """
  Executes operations in a round-robin fashion across adapters.

  Useful for load balancing across multiple adapters.

  ## Examples

      iex> adapters = [:cache1, :cache2, :cache3]
      iex> PrismaticStorage.Router.round_robin_execute(adapters, :get, ["key"])
      {:ok, "value"}  # Executed on :cache1 (first in rotation)

  """
  @spec round_robin_execute([adapter_name()], operation(), args()) ::
          {:ok, result()} | {:error, error()}
  @spec round_robin_execute(term(), term(), term()) :: term()
  def round_robin_execute(adapter_names, operation, args) do
    case get_next_adapter(adapter_names) do
      {:ok, adapter_name} ->
        case Registry.get_adapter(adapter_name) do
          {:ok, adapter} ->
            # Apply operation and return result as-is (it's already in {:ok, _} or {:error, _} format)
            apply(adapter.__struct__, operation, [adapter | args])

          error ->
            error
        end

      error ->
        error
    end
  end

  @doc """
  Executes an operation with automatic failover to fallback adapters.

  If the primary adapter fails or is unhealthy, automatically falls back to the specified
  fallback adapters in order. Emits telemetry events for degraded mode operations.

  ## Failover Strategy

  - **Meilisearch → ETS**: When full-text search unavailable, fall back to in-memory storage
  - **KuzuDB → Ecto**: When graph database unavailable, fall back to PostgreSQL

  ## Options

  - `:check_health` - Whether to check adapter health before execution (default: true)
  - `:emit_degraded_event` - Whether to emit degraded mode telemetry (default: true)

  ## Examples

      # Search operation with Meilisearch → ETS failover
      {:ok, result, meta} = PrismaticStorage.Router.execute_with_failover(
        :meilisearch,
        [:ets],
        :query,
        [{:search, "user"}, []]
      )
      # => {:ok, [...results...], %{adapter_used: :ets, degraded: true}}

      # Graph operation with KuzuDB → Ecto failover
      {:ok, result, meta} = PrismaticStorage.Router.execute_with_failover(
        :kuzudb,
        [:ecto],
        :query,
        [{:graph_traversal, start_node: "user:1"}, []]
      )
      # => {:ok, [...results...], %{adapter_used: :ecto, degraded: true}}

  """
  @spec execute_with_failover(adapter_name(), [adapter_name()], operation(), args(), keyword()) ::
          {:ok, result(), map()} | {:error, error()}
  @spec execute_with_failover(term(), term(), term(), term(), term()) :: term()
  def execute_with_failover(primary_adapter, fallback_adapters, operation, args, opts \\ []) do
    check_health = Keyword.get(opts, :check_health, true)
    emit_degraded_event = Keyword.get(opts, :emit_degraded_event, true)

    # Try primary adapter first
    case execute_with_health_check(primary_adapter, operation, args, check_health) do
      {:ok, result} ->
        # Primary adapter succeeded
        {:ok, result, %{adapter_used: primary_adapter, degraded: false}}

      {:error, reason} ->
        # Primary adapter failed, try fallbacks
        require Logger

        Logger.warning(
          "Primary adapter #{primary_adapter} failed (#{inspect(reason)}), trying fallbacks: #{inspect(fallback_adapters)}"
        )

        execute_failover(
          primary_adapter,
          fallback_adapters,
          operation,
          args,
          check_health,
          emit_degraded_event,
          reason
        )
    end
  end

  # Private functions

  defp execute_until_success_impl([], _operation, _args, errors) do
    # All adapters failed, return the last error or a generic failure
    case List.last(errors) do
      nil -> {:error, :no_adapters}
      {_name, error} -> {:error, error}
    end
  end

  defp execute_until_success_impl([name | rest], operation, args, errors) do
    case Registry.get_adapter(name) do
      {:ok, adapter} ->
        case apply(adapter.__struct__, operation, [adapter | args]) do
          {:ok, result} ->
            {:ok, result}

          {:error, reason} ->
            execute_until_success_impl(rest, operation, args, [{name, reason} | errors])

          :ok ->
            # Handle operations that return :ok instead of {:ok, result}
            :ok
        end

      {:error, :adapter_not_found} ->
        execute_until_success_impl(rest, operation, args, [{name, :adapter_not_found} | errors])
    end
  end

  defp execute_with_retry_impl(
         adapter_name,
         operation,
         args,
         attempt,
         max_retries,
         retry_delay,
         backoff_factor
       ) do
    case Registry.get_adapter(adapter_name) do
      {:ok, adapter} ->
        case apply(adapter.__struct__, operation, [adapter | args]) do
          {:ok, result} ->
            {:ok, result}

          {:error, _reason} when attempt < max_retries ->
            # Use receive/after instead of Process.sleep to allow message handling
            # and avoid blocking the process scheduler
            ref = make_ref()
            Process.send_after(self(), {__MODULE__, :retry_delay_complete, ref}, retry_delay)

            receive do
              {__MODULE__, :retry_delay_complete, ^ref} -> :ok
            after
              # Safety timeout slightly longer than delay
              retry_delay + 100 -> :ok
            end

            new_delay = retry_delay * backoff_factor

            execute_with_retry_impl(
              adapter_name,
              operation,
              args,
              attempt + 1,
              max_retries,
              new_delay,
              backoff_factor
            )

          {:error, reason} ->
            {:error, {:max_retries_exceeded, reason}}

          :ok ->
            :ok
        end

      error ->
        error
    end
  end

  defp get_next_adapter(adapter_names) do
    case adapter_names do
      [] -> {:error, :no_adapters}
      [first | _] -> {:ok, first}
    end
  end

  # Failover implementation

  defp execute_with_health_check(adapter_name, operation, args, check_health) do
    if check_health and not adapter_healthy?(adapter_name) do
      {:error, :adapter_unhealthy}
    else
      case Registry.get_adapter(adapter_name) do
        {:ok, adapter} ->
          apply(adapter.__struct__, operation, [adapter | args])

        error ->
          error
      end
    end
  end

  defp execute_failover(
         primary_adapter,
         [],
         _operation,
         _args,
         _check_health,
         _emit_degraded_event,
         primary_error
       ) do
    # All fallbacks exhausted
    {:error,
     {:all_adapters_failed,
      %{primary_adapter: primary_adapter, primary_error: primary_error, fallbacks_exhausted: true}}}
  end

  defp execute_failover(
         primary_adapter,
         [fallback | rest_fallbacks],
         operation,
         args,
         check_health,
         emit_degraded_event,
         primary_error
       ) do
    case execute_with_health_check(fallback, operation, args, check_health) do
      {:ok, result} ->
        # Fallback succeeded - emit degraded mode event
        if emit_degraded_event do
          emit_degraded_mode_event(primary_adapter, fallback, operation, primary_error)
        end

        {:ok, result,
         %{
           adapter_used: fallback,
           degraded: true,
           primary_adapter: primary_adapter,
           primary_error: primary_error
         }}

      {:error, fallback_error} ->
        require Logger

        Logger.warning(
          "Fallback adapter #{fallback} also failed (#{inspect(fallback_error)}), trying remaining fallbacks"
        )

        # Try next fallback
        execute_failover(
          primary_adapter,
          rest_fallbacks,
          operation,
          args,
          check_health,
          emit_degraded_event,
          primary_error
        )
    end
  end

  defp adapter_healthy?(adapter_name) do
    case Registry.get_adapter(adapter_name) do
      {:ok, adapter} ->
        case PrismaticStorage.Health.check_adapter(adapter, timeout: 1000) do
          {:ok, %{status: :healthy}} -> true
          {:ok, %{status: :degraded}} -> true
          _ -> false
        end

      _ ->
        false
    end
  end

  defp emit_degraded_mode_event(primary_adapter, fallback_adapter, operation, error) do
    PrismaticStorage.Telemetry.emit_event(
      [:prismatic_storage, :failover, :degraded_mode],
      %{
        count: 1
      },
      %{
        primary_adapter: primary_adapter,
        fallback_adapter: fallback_adapter,
        operation: operation,
        error: error,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end
end

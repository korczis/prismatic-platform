defmodule PrismaticStorage.Failover do
  @moduledoc """
  Automatic failover coordination for storage adapters with circuit breaker integration.

  This module provides intelligent failover between storage adapters when primary
  services (Meilisearch, KuzuDB) become unavailable. It integrates with the circuit
  breaker system to detect failures and automatically falls back to reliable adapters
  (ETS, Ecto).

  ## Failover Strategy

  **Search Operations** (Meilisearch → ETS):
  1. Try Meilisearch (primary)
  2. If circuit open → fall back to ETS in-memory search
  3. Emit degraded mode telemetry

  **Graph Operations** (KuzuDB → Ecto):
  1. Try KuzuDB (primary)
  2. If circuit open → fall back to Ecto relational queries
  3. Emit degraded mode telemetry

  **Database Operations** (Ecto only):
  - No failover needed - Ecto is the primary and fallback

  ## Configuration

      config :prismatic_storage, PrismaticStorage.Failover,
        search: [primary: :meilisearch, fallback: :ets],
        graph: [primary: :kuzudb, fallback: :ecto],
        emit_telemetry: true

  ## Examples

      # Search with automatic failover
      case PrismaticStorage.Failover.search(query) do
        {:ok, results, :primary} -> # Meilisearch succeeded
        {:ok, results, :fallback} -> # Fell back to ETS (degraded mode)
        {:error, reason} -> # Both failed
      end

      # Graph query with automatic failover
      case PrismaticStorage.Failover.graph_query(cypher_query) do
        {:ok, results, :primary} -> # KuzuDB succeeded
        {:ok, results, :fallback} -> # Fell back to Ecto
        {:error, reason} -> # Both failed
      end

      # Get current degraded mode status
      PrismaticStorage.Failover.degraded_mode_status()
      # => %{search: :degraded, graph: :healthy, overall: :degraded}

  """

  require Logger

  alias PrismaticStorage.CircuitBreaker

  @type query :: term()
  @type result :: term()
  @type mode :: :primary | :fallback
  @type status :: :healthy | :degraded

  @default_config %{
    search: [primary: :meilisearch, fallback: :ets],
    graph: [primary: :kuzudb, fallback: :ecto],
    emit_telemetry: true
  }

  @doc """
  Executes a search operation with automatic failover.

  Tries Meilisearch first, falls back to ETS if circuit is open.

  ## Examples

      PrismaticStorage.Failover.search(%{index: "users", query: "john"})
      # => {:ok, results, :primary} | {:ok, results, :fallback} | {:error, reason}

  """
  @spec search(query()) :: {:ok, result(), mode()} | {:error, term()}
  def search(query) do
    config = get_config(:search)
    primary = Keyword.get(config, :primary, :meilisearch)
    fallback = Keyword.get(config, :fallback, :ets)

    execute_with_failover(:search, primary, fallback, :search_operation, [query])
  end

  @doc """
  Executes a graph query with automatic failover.

  Tries KuzuDB first, falls back to Ecto relational queries if circuit is open.

  ## Examples

      PrismaticStorage.Failover.graph_query("MATCH (n:User) RETURN n")
      # => {:ok, results, :primary} | {:ok, results, :fallback} | {:error, reason}

  """
  @spec graph_query(query()) :: {:ok, result(), mode()} | {:error, term()}
  def graph_query(query) do
    config = get_config(:graph)
    primary = Keyword.get(config, :primary, :kuzudb)
    fallback = Keyword.get(config, :fallback, :ecto)

    execute_with_failover(:graph, primary, fallback, :graph_query, [query])
  end

  @doc """
  Executes operation with automatic failover between primary and fallback adapters.

  ## Examples

      PrismaticStorage.Failover.execute_with_failover(
        :search,
        :meilisearch,
        :ets,
        :search_operation,
        [query]
      )

  """
  @spec execute_with_failover(atom(), atom(), atom(), atom(), list()) ::
          {:ok, result(), mode()} | {:error, term()}
  @spec execute_with_failover(term(), term(), term(), term(), term()) :: term()
  def execute_with_failover(operation_type, primary_adapter, fallback_adapter, operation, args) do
    primary_circuit = adapter_to_circuit(primary_adapter)

    # Check circuit breaker status first
    case CircuitBreaker.status(primary_circuit) do
      :ok ->
        # Circuit closed - try primary
        case try_adapter(primary_adapter, operation, args) do
          {:ok, result} ->
            {:ok, result, :primary}

          {:error, _reason} ->
            # Primary failed - try fallback
            Logger.warning(
              "Primary adapter #{primary_adapter} failed, falling back to #{fallback_adapter}"
            )

            emit_degraded_mode_event(operation_type, primary_adapter, fallback_adapter, :failure)
            execute_fallback(operation_type, fallback_adapter, operation, args)
        end

      :blown ->
        # Circuit open - immediately use fallback
        Logger.warning(
          "Circuit breaker OPEN for #{primary_adapter}, using fallback #{fallback_adapter}"
        )

        emit_degraded_mode_event(operation_type, primary_adapter, fallback_adapter, :circuit_open)
        execute_fallback(operation_type, fallback_adapter, operation, args)

      {:error, :not_found} ->
        # Circuit breaker not installed - treat as healthy and try primary
        Logger.warning("Circuit breaker not found for #{primary_circuit}, trying primary anyway")

        case try_adapter(primary_adapter, operation, args) do
          {:ok, result} -> {:ok, result, :primary}
          {:error, _} -> execute_fallback(operation_type, fallback_adapter, operation, args)
        end
    end
  end

  @doc """
  Returns current degraded mode status for all monitored services.

  ## Examples

      PrismaticStorage.Failover.degraded_mode_status()
      # => %{
      #   search: :degraded,    # Meilisearch circuit open
      #   graph: :healthy,      # KuzuDB circuit closed
      #   overall: :degraded    # At least one service degraded
      # }

  """
  @spec degraded_mode_status() :: %{
          search: status(),
          graph: status(),
          overall: status()
        }
  @spec degraded_mode_status() :: term()
  def degraded_mode_status do
    search_status =
      case CircuitBreaker.status(:meilisearch) do
        :ok -> :healthy
        :blown -> :degraded
        _ -> :unknown
      end

    graph_status =
      case CircuitBreaker.status(:kuzudb) do
        :ok -> :healthy
        :blown -> :degraded
        _ -> :unknown
      end

    overall_status =
      cond do
        search_status == :degraded or graph_status == :degraded -> :degraded
        search_status == :unknown or graph_status == :unknown -> :degraded
        true -> :healthy
      end

    %{
      search: search_status,
      graph: graph_status,
      overall: overall_status
    }
  end

  @doc """
  Checks if the system is currently in degraded mode.

  Returns `true` if any circuit breaker is open.

  ## Examples

      if PrismaticStorage.Failover.degraded_mode?() do
        Logger.warning("System running in degraded mode")
      end

  """
  @spec degraded_mode?() :: boolean()
  def degraded_mode? do
    status = degraded_mode_status()
    status.overall == :degraded
  end

  # Private Functions

  defp execute_fallback(operation_type, fallback_adapter, operation, args) do
    case try_adapter(fallback_adapter, operation, args) do
      {:ok, result} ->
        {:ok, result, :fallback}

      {:error, reason} ->
        Logger.error(
          "Fallback adapter #{fallback_adapter} also failed for #{operation_type}: #{inspect(reason)}"
        )

        emit_total_failure_event(operation_type, fallback_adapter, reason)
        {:error, {:fallback_failed, reason}}
    end
  end

  defp try_adapter(adapter_name, operation, args) do
    case PrismaticStorage.Registry.get_adapter(adapter_name) do
      {:ok, adapter} ->
        apply(adapter.__struct__, operation, [adapter | args])

      {:error, :adapter_not_found} ->
        {:error, {:adapter_not_found, adapter_name}}
    end
  rescue
    exception ->
      Logger.error("""
      Adapter #{adapter_name} raised exception:
      #{inspect(exception)}
      #{Exception.format_stacktrace(__STACKTRACE__)}
      """)

      {:error, {:adapter_exception, exception}}
  end

  defp adapter_to_circuit(:meilisearch), do: :meilisearch
  defp adapter_to_circuit(:kuzudb), do: :kuzudb
  defp adapter_to_circuit(:ets), do: :ets
  defp adapter_to_circuit(:ecto), do: :ecto
  defp adapter_to_circuit(adapter), do: adapter

  defp emit_degraded_mode_event(operation_type, primary, fallback, reason) do
    if get_config_value(:emit_telemetry, true) do
      :telemetry.execute(
        [:prismatic_storage, :failover, :degraded_mode],
        %{timestamp: System.system_time()},
        %{
          operation_type: operation_type,
          primary_adapter: primary,
          fallback_adapter: fallback,
          reason: reason
        }
      )

      # Also emit to PubSub for UI notifications
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "storage:degraded_mode",
        {:degraded_mode, operation_type, primary, fallback, reason}
      )
    end
  end

  defp emit_total_failure_event(operation_type, fallback_adapter, reason) do
    if get_config_value(:emit_telemetry, true) do
      :telemetry.execute(
        [:prismatic_storage, :failover, :total_failure],
        %{timestamp: System.system_time()},
        %{
          operation_type: operation_type,
          fallback_adapter: fallback_adapter,
          reason: reason
        }
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "storage:total_failure",
        {:total_failure, operation_type, fallback_adapter, reason}
      )
    end
  end

  defp get_config(operation_type) do
    Application.get_env(:prismatic_storage, __MODULE__, @default_config)
    |> Map.get(operation_type, @default_config[operation_type])
  end

  defp get_config_value(key, default) do
    Application.get_env(:prismatic_storage, __MODULE__, @default_config)
    |> Map.get(key, default)
  end
end

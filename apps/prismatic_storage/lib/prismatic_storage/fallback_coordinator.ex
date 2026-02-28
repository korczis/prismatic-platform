defmodule PrismaticStorage.FallbackCoordinator do
  @moduledoc """
  Coordinates fallback routing for storage adapters when services become unavailable.

  This GenServer tracks adapter health status and provides fallback routing logic
  to ensure the system stays operational even when external services fail. It works
  with the existing CircuitBreaker system to provide graceful degradation.

  ## Features

  - **Health Tracking**: Monitors availability of all storage adapters
  - **Fallback Routing**: Automatically routes operations to fallback adapters
  - **Telemetry Integration**: Emits events when fallback is triggered
  - **Circuit Breaker Integration**: Works with existing CircuitBreaker system

  ## Fallback Strategy

  - **Meilisearch unavailable** → Routes reads to ETS
  - **KuzuDB unavailable** → Routes graph queries to ETS or Ecto
  - **Redis unavailable** → Routes cache operations to ETS
  - **Ecto unavailable** → Routes to ETS (emergency fallback)

  ## Usage

      # Check adapter availability
      PrismaticStorage.FallbackCoordinator.adapter_available?(:meilisearch)
      # => true

      # Get fallback adapter for a service
      PrismaticStorage.FallbackCoordinator.get_fallback_adapter(:meilisearch)
      # => :ets

      # Route an operation with fallback
      PrismaticStorage.FallbackCoordinator.route_operation(:read, :meilisearch)
      # => {:ok, :meilisearch} or {:fallback, :ets, :service_unavailable}

  ## Telemetry Events

  Emits `[:storage, :adapter, :fallback]` events with metadata:
  - `:original_adapter` - The adapter that failed
  - `:fallback_adapter` - The adapter being used as fallback
  - `:reason` - Why fallback was triggered
  - `:operation` - The type of operation being performed
  """

  use GenServer
  require Logger

  @typedoc "Adapter identifier"
  @type adapter :: :ets | :ecto | :meilisearch | :kuzudb | :redis | :core

  @typedoc "Adapter status"
  @type adapter_status :: :healthy | :degraded | :unavailable

  @typedoc "Operation type"
  @type operation :: :read | :write | :search | :graph_query | :cache

  @typedoc "Fallback reason"
  @type fallback_reason :: :service_unavailable | :circuit_open | :timeout | :error

  # Fallback routing table - defines which adapter to fall back to
  @fallback_routes %{
    meilisearch: :ets,
    kuzudb: :ets,
    redis: :ets,
    ecto: :ets,
    # ETS has no fallback - it's the last resort
    ets: nil
  }

  # Client API

  @doc """
  Starts the FallbackCoordinator GenServer.

  ## Options

  - `:name` - Registered name for the GenServer (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Checks if a specific adapter is currently available.

  ## Examples

      iex> PrismaticStorage.FallbackCoordinator.adapter_available?(:meilisearch)
      true

      iex> PrismaticStorage.FallbackCoordinator.adapter_available?(:kuzudb)
      false
  """
  @spec adapter_available?(adapter()) :: boolean()
  def adapter_available?(adapter) do
    GenServer.call(__MODULE__, {:adapter_available?, adapter}, 30_000)
  end

  @doc """
  Gets the fallback adapter for a given adapter.

  Returns the adapter to use when the specified adapter is unavailable.

  ## Examples

      iex> PrismaticStorage.FallbackCoordinator.get_fallback_adapter(:meilisearch)
      :ets

      iex> PrismaticStorage.FallbackCoordinator.get_fallback_adapter(:ets)
      nil
  """
  @spec get_fallback_adapter(adapter()) :: adapter() | nil
  def get_fallback_adapter(adapter) do
    Map.get(@fallback_routes, adapter)
  end

  @doc """
  Routes an operation to the appropriate adapter, using fallback if necessary.

  Returns `{:ok, adapter}` if the primary adapter is available, or
  `{:fallback, fallback_adapter, reason}` if fallback is used.

  ## Examples

      iex> PrismaticStorage.FallbackCoordinator.route_operation(:read, :meilisearch)
      {:ok, :meilisearch}

      iex> # When meilisearch is down
      iex> PrismaticStorage.FallbackCoordinator.route_operation(:search, :meilisearch)
      {:fallback, :ets, :service_unavailable}
  """
  @spec route_operation(operation(), adapter()) ::
          {:ok, adapter()} | {:fallback, adapter(), fallback_reason()} | {:error, term()}
  @spec route_operation(term(), term()) :: term()
  def route_operation(operation, adapter) do
    GenServer.call(__MODULE__, {:route_operation, operation, adapter}, 30_000)
  end

  @doc """
  Reports adapter health status.

  This should be called by adapters or health checkers to update the
  availability status of an adapter.

  ## Examples

      iex> PrismaticStorage.FallbackCoordinator.report_health(:meilisearch, :healthy)
      :ok

      iex> PrismaticStorage.FallbackCoordinator.report_health(:kuzudb, :unavailable)
      :ok
  """
  @spec report_health(adapter(), adapter_status()) :: :ok
  def report_health(adapter, status) do
    GenServer.cast(__MODULE__, {:report_health, adapter, status})
  end

  @doc """
  Gets the current health status of all adapters.

  Returns a map of adapter names to their current status.

  ## Examples

      iex> PrismaticStorage.FallbackCoordinator.get_health_status()
      %{
        ets: :healthy,
        ecto: :healthy,
        meilisearch: :healthy,
        kuzudb: :unavailable,
        redis: :healthy
      }
  """
  @spec get_health_status() :: %{adapter() => adapter_status()}
  def get_health_status do
    GenServer.call(__MODULE__, :get_health_status, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("[FallbackCoordinator] Starting storage fallback coordinator")

    # Initialize all adapters as healthy
    initial_state = %{
      adapter_status: %{
        core: :healthy,
        ets: :healthy,
        ecto: :healthy,
        meilisearch: :healthy,
        kuzudb: :healthy,
        redis: :healthy
      },
      fallback_count: %{},
      last_health_check: %{}
    }

    # Schedule periodic health checks
    schedule_health_check()

    {:ok, initial_state}
  end

  @impl true
  def handle_call({:adapter_available?, adapter}, _from, state) do
    status = Map.get(state.adapter_status, adapter, :unavailable)
    available = status == :healthy
    {:reply, available, state}
  end

  @impl true
  def handle_call({:route_operation, operation, adapter}, _from, state) do
    status = Map.get(state.adapter_status, adapter, :unavailable)

    result =
      case status do
        :healthy ->
          {:ok, adapter}

        _ ->
          fallback_adapter = get_fallback_adapter(adapter)

          if fallback_adapter do
            reason = determine_fallback_reason(adapter, state)

            # Emit telemetry event
            emit_fallback_event(operation, adapter, fallback_adapter, reason)

            # Update fallback count
            new_state = update_fallback_count(state, adapter)

            Logger.warning(
              "[FallbackCoordinator] Routing #{operation} from #{adapter} to #{fallback_adapter}: #{reason}"
            )

            # Return the updated state for the next handle_call
            send(self(), {:update_state, new_state})

            {:fallback, fallback_adapter, reason}
          else
            {:error, :no_fallback_available}
          end
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_health_status, _from, state) do
    {:reply, state.adapter_status, state}
  end

  @impl true
  def handle_cast({:report_health, adapter, new_status}, state) do
    old_status = Map.get(state.adapter_status, adapter)

    # Log status changes
    if old_status != new_status do
      Logger.info(
        "[FallbackCoordinator] Adapter #{adapter} status changed: #{old_status} -> #{new_status}"
      )

      # Emit telemetry event for status change
      :telemetry.execute(
        [:storage, :adapter, :status_change],
        %{timestamp: System.system_time()},
        %{adapter: adapter, old_status: old_status, new_status: new_status}
      )
    end

    new_state = %{
      state
      | adapter_status: Map.put(state.adapter_status, adapter, new_status),
        last_health_check: Map.put(state.last_health_check, adapter, System.system_time())
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform health checks on all adapters
    new_state = perform_health_checks(state)

    # Schedule next health check
    schedule_health_check()

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:update_state, new_state}, _old_state) do
    {:noreply, new_state}
  end

  # Private Functions

  defp schedule_health_check do
    # Check health every 30 seconds
    Process.send_after(self(), :health_check, 30_000)
  end

  defp perform_health_checks(state) do
    # Check each adapter's health via circuit breaker status
    adapters = [:meilisearch, :kuzudb, :redis, :ecto]

    new_adapter_status =
      Enum.reduce(adapters, state.adapter_status, fn adapter, status_map ->
        # Use circuit breaker status to determine health
        adapter_status =
          case PrismaticStorage.CircuitBreaker.status(adapter) do
            :closed -> :healthy
            :half_open -> :degraded
            :open -> :unavailable
            _ -> Map.get(status_map, adapter, :healthy)
          end

        Map.put(status_map, adapter, adapter_status)
      end)

    %{state | adapter_status: new_adapter_status}
  end

  defp determine_fallback_reason(adapter, state) do
    # Check circuit breaker status
    case PrismaticStorage.CircuitBreaker.status(adapter) do
      :open -> :circuit_open
      :half_open -> :service_unavailable
      _ -> Map.get(state.adapter_status, adapter) |> status_to_reason()
    end
  end

  defp status_to_reason(:unavailable), do: :service_unavailable
  defp status_to_reason(:degraded), do: :degraded_performance
  defp status_to_reason(_), do: :service_unavailable

  defp emit_fallback_event(operation, original_adapter, fallback_adapter, reason) do
    :telemetry.execute(
      [:storage, :adapter, :fallback],
      %{
        count: 1,
        timestamp: System.system_time()
      },
      %{
        operation: operation,
        original_adapter: original_adapter,
        fallback_adapter: fallback_adapter,
        reason: reason
      }
    )
  end

  defp update_fallback_count(state, adapter) do
    count = Map.get(state.fallback_count, adapter, 0) + 1
    %{state | fallback_count: Map.put(state.fallback_count, adapter, count)}
  end
end

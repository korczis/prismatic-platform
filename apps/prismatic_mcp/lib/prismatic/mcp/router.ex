defmodule Prismatic.MCP.Router do
  @moduledoc """
  Intelligent Router for MCP Gateway - Phase 6.

  Provides advanced request routing with multiple load balancing strategies:
  - Round-robin (default)
  - Least connections
  - Weighted round-robin
  - Capability-based routing
  - Health-aware routing

  ## Routing Strategies

  - `:round_robin` - Distribute requests evenly across instances
  - `:least_connections` - Route to instance with fewest active connections
  - `:weighted` - Route based on instance weights
  - `:capability` - Route based on capability requirements
  - `:health_aware` - Prioritize healthy instances

  ## Metrics Tracked

  - Active connections per instance
  - Request counts
  - Response times
  - Error rates
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.{Capability, Discovery}

  @table_name :mcp_router_metrics
  @default_strategy :round_robin

  # Client API

  @doc """
  Starts the Router.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Route a request to an optimal instance.

  ## Options

  - `:strategy` - Routing strategy (default: :round_robin)
  - `:capability` - Required capability name
  - `:version` - Required capability version
  - `:exclude` - List of instance IDs to exclude

  ## Examples

      iex> Prismatic.MCP.Router.route_request()
      {:ok, "instance-1"}

      iex> Prismatic.MCP.Router.route_request(strategy: :least_connections)
      {:ok, "instance-2"}

      iex> Prismatic.MCP.Router.route_request(capability: "tools", version: "~> 1.0")
      {:ok, "instance-1"}
  """
  @spec route_request(term()) :: term()
  def route_request(opts \\ []) do
    GenServer.call(__MODULE__, {:route_request, opts}, 30_000)
  end

  @doc """
  Record request start for an instance.

  Increments active connection count.
  """
  @spec record_request_start(term()) :: term()
  def record_request_start(instance_id) do
    GenServer.cast(__MODULE__, {:request_start, instance_id})
  end

  @doc """
  Record request completion for an instance.

  Decrements active connection count and updates metrics.
  """
  @spec record_request_complete(term(), term(), term()) :: term()
  def record_request_complete(instance_id, duration_ms, result) do
    GenServer.cast(__MODULE__, {:request_complete, instance_id, duration_ms, result})
  end

  @doc """
  Get routing metrics for all instances.

  ## Examples

      iex> Prismatic.MCP.Router.get_metrics()
      %{
        "instance-1" => %{
          active_connections: 2,
          total_requests: 150,
          avg_response_time_ms: 125.5,
          error_rate: 0.02
        }
      }
  """
  @spec get_metrics() :: {:ok, term()} | {:error, term()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Get metrics for a specific instance.
  """
  @spec get_instance_metrics(term()) :: {:ok, term()} | {:error, term()}
  def get_instance_metrics(instance_id) do
    case :ets.lookup(@table_name, instance_id) do
      [{^instance_id, metrics}] -> {:ok, metrics}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Set weight for an instance (for weighted routing).

  Weight must be a positive integer (default: 1).
  """
  @spec set_instance_weight(term(), term()) :: term()
  def set_instance_weight(instance_id, weight) when is_integer(weight) and weight > 0 do
    GenServer.call(__MODULE__, {:set_weight, instance_id, weight}, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [:named_table, :public, :set, {:read_concurrency, true}])

        existing ->
          existing
      end

    state = %{
      table: table,
      round_robin_index: 0
    }

    Logger.info("MCP Router started")

    {:ok, state}
  end

  @impl true
  def terminate(_reason, _state) do
    safe_delete_table(@table_name)
    :ok
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:route_request, opts}, _from, state) do
    strategy = Keyword.get(opts, :strategy, @default_strategy)
    exclude = Keyword.get(opts, :exclude, [])

    result =
      case strategy do
        :round_robin ->
          route_round_robin(state, exclude)

        :least_connections ->
          route_least_connections(exclude)

        :weighted ->
          route_weighted(state, exclude)

        :capability ->
          route_by_capability(opts, exclude)

        :health_aware ->
          route_health_aware(exclude)

        _ ->
          {:error, :invalid_strategy}
      end

    new_state =
      case {strategy, result} do
        {:round_robin, {:ok, _instance_id}} ->
          %{state | round_robin_index: state.round_robin_index + 1}

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    all_metrics = :ets.tab2list(@table_name) |> Enum.into(%{})
    {:reply, all_metrics, state}
  end

  @impl true
  def handle_call({:set_weight, instance_id, weight}, _from, state) do
    metrics = get_or_create_metrics(instance_id)
    updated = Map.put(metrics, :weight, weight)
    :ets.insert(@table_name, {instance_id, updated})

    Logger.debug("Set weight for #{instance_id}: #{weight}")

    {:reply, :ok, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:request_start, instance_id}, state) do
    metrics = get_or_create_metrics(instance_id)
    updated = %{metrics | active_connections: metrics.active_connections + 1}
    :ets.insert(@table_name, {instance_id, updated})

    :telemetry.execute(
      [:mcp, :router, :request, :start],
      %{active_connections: updated.active_connections},
      %{instance_id: instance_id}
    )

    {:noreply, state}
  end

  @impl true
  def handle_cast({:request_complete, instance_id, duration_ms, result}, state) do
    metrics = get_or_create_metrics(instance_id)

    # Update metrics
    new_total = metrics.total_requests + 1
    new_errors = if result == :error, do: metrics.total_errors + 1, else: metrics.total_errors

    # Calculate new average response time
    current_avg = metrics.avg_response_time_ms
    new_avg = (current_avg * metrics.total_requests + duration_ms) / new_total

    updated = %{
      metrics
      | active_connections: max(0, metrics.active_connections - 1),
        total_requests: new_total,
        total_errors: new_errors,
        avg_response_time_ms: new_avg,
        error_rate: new_errors / new_total
    }

    :ets.insert(@table_name, {instance_id, updated})

    :telemetry.execute(
      [:mcp, :router, :request, :complete],
      %{
        duration: duration_ms,
        active_connections: updated.active_connections
      },
      %{instance_id: instance_id, result: result}
    )

    {:noreply, state}
  end

  # Private Helpers - ETS Cleanup

  defp safe_delete_table(table) do
    if :ets.whereis(table) != :undefined, do: :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end

  # Private Helpers - Routing Strategies

  defp route_round_robin(state, exclude) do
    case get_available_instances(exclude) do
      [] ->
        {:error, :no_instances}

      instances ->
        index = rem(state.round_robin_index, length(instances))
        instance = Enum.at(instances, index)
        {:ok, instance.id}
    end
  end

  defp route_least_connections(exclude) do
    case get_available_instances(exclude) do
      [] ->
        {:error, :no_instances}

      instances ->
        # Find instance with least active connections
        instance =
          Enum.min_by(instances, fn inst ->
            case get_instance_metrics(inst.id) do
              {:ok, metrics} -> metrics.active_connections
              {:error, :not_found} -> 0
            end
          end)

        {:ok, instance.id}
    end
  end

  defp route_weighted(state, exclude) do
    case get_available_instances(exclude) do
      [] ->
        {:error, :no_instances}

      instances ->
        # Build weighted list
        weighted_instances =
          Enum.flat_map(instances, fn inst ->
            weight =
              case get_instance_metrics(inst.id) do
                {:ok, metrics} -> Map.get(metrics, :weight, 1)
                {:error, :not_found} -> 1
              end

            List.duplicate(inst, weight)
          end)

        if weighted_instances == [] do
          {:error, :no_instances}
        else
          index = rem(state.round_robin_index, length(weighted_instances))
          instance = Enum.at(weighted_instances, index)
          {:ok, instance.id}
        end
    end
  end

  defp route_by_capability(opts, exclude) do
    capability_name = Keyword.get(opts, :capability)
    version = Keyword.get(opts, :version)
    features = Keyword.get(opts, :features, [])

    if capability_name do
      # Find instances with required capability
      capable_instances =
        Capability.find_instances(capability_name,
          version: version,
          features: features
        )

      # Filter out excluded instances
      available = Enum.reject(capable_instances, fn id -> id in exclude end)

      case available do
        [] -> {:error, :no_compatible_instances}
        [instance_id | _] -> {:ok, instance_id}
      end
    else
      {:error, :missing_capability_requirement}
    end
  end

  defp route_health_aware(exclude) do
    case get_available_instances(exclude) do
      [] ->
        {:error, :no_instances}

      instances ->
        # Sort by error rate (ascending) and response time (ascending)
        sorted =
          Enum.sort_by(instances, fn inst ->
            case get_instance_metrics(inst.id) do
              {:ok, metrics} ->
                {metrics.error_rate, metrics.avg_response_time_ms}

              {:error, :not_found} ->
                {0.0, 0.0}
            end
          end)

        instance = hd(sorted)
        {:ok, instance.id}
    end
  end

  # Private Helpers - General

  defp get_available_instances(exclude) do
    Discovery.list_instances()
    |> Enum.filter(fn inst ->
      inst.status == :online and inst.id not in exclude
    end)
  end

  defp get_or_create_metrics(instance_id) do
    case :ets.lookup(@table_name, instance_id) do
      [{^instance_id, metrics}] ->
        metrics

      [] ->
        default_metrics = %{
          active_connections: 0,
          total_requests: 0,
          total_errors: 0,
          avg_response_time_ms: 0.0,
          error_rate: 0.0,
          weight: 1
        }

        :ets.insert(@table_name, {instance_id, default_metrics})
        default_metrics
    end
  end
end

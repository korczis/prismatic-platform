defmodule Prismatic.MCP.Discovery do
  @moduledoc """
  Discovery Service for MCP Gateway - Phase 1 (Variant A).

  Manages registry of external MCP server instances:
  - ETS-backed instance storage
  - Health check tracking
  - Round-robin routing support
  - Automatic instance discovery

  ## State Structure

      %{
        table: :mcp_instances,
        health_check_interval: 30_000
      }

  ## ETS Schema

      {instance_id, %{
        id: string(),
        url: string(),
        status: :online | :offline,
        capabilities: [string()],
        last_seen: DateTime.t(),
        last_health_check: DateTime.t(),
        health_check_failures: non_neg_integer(),
        metadata: map()
      }}
  """

  use GenServer
  require Logger

  @table_name :mcp_instances
  @health_check_interval 30_000

  # Client API

  @doc """
  Starts the Discovery Service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new MCP instance.

  ## Examples

      iex> Prismatic.MCP.Discovery.register_instance(%{
      ...>   id: "instance-1",
      ...>   url: "http://localhost:5000/mcp",
      ...>   capabilities: ["tools", "resources"]
      ...> })
      :ok
  """
  @spec register_instance(term()) :: term()
  def register_instance(instance) do
    GenServer.call(__MODULE__, {:register, instance}, 30_000)
  end

  @doc """
  List all registered instances.

  ## Examples

      iex> Prismatic.MCP.Discovery.list_instances()
      [%{id: "instance-1", url: "http://localhost:5000/mcp", ...}]
  """
  @spec list_instances() :: list()
  def list_instances do
    GenServer.call(__MODULE__, :list_instances, 30_000)
  end

  @doc """
  Get instance by ID.
  """
  @spec get_instance(term()) :: {:ok, term()} | {:error, term()}
  def get_instance(instance_id) do
    case :ets.lookup(@table_name, instance_id) do
      [{^instance_id, instance}] -> {:ok, instance}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get next available instance (round-robin).
  """
  @spec next_instance() :: term()
  def next_instance do
    GenServer.call(__MODULE__, :next_instance, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    # Check if table already exists (from previous run) and reuse it, or create new
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [:named_table, :public, :set, {:read_concurrency, true}])

        _existing ->
          # Table already exists, reuse it
          @table_name
      end

    # Schedule periodic health checks
    schedule_health_check()

    state = %{
      table: table,
      health_check_interval: @health_check_interval,
      round_robin_index: 0
    }

    Logger.info("MCP Discovery Service started with table: #{@table_name}")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:register, instance}, _from, state) do
    instance_id = Map.get(instance, :id, generate_id())

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    entry = %{
      id: instance_id,
      url: Map.fetch!(instance, :url),
      status: :online,
      capabilities: Map.get(instance, :capabilities, []),
      last_seen: now,
      last_health_check: now,
      health_check_failures: 0,
      metadata: Map.get(instance, :metadata, %{})
    }

    :ets.insert(@table_name, {instance_id, entry})

    Logger.info("Registered MCP instance: #{instance_id} at #{entry.url}")

    :telemetry.execute(
      [:mcp, :discovery, :instance, :registered],
      %{total_instances: :ets.info(@table_name, :size)},
      %{instance_id: instance_id, url: entry.url}
    )

    # Broadcast instance registration via PubSub
    Prismatic.MCP.PubSub.broadcast_instance_registered(instance_id, entry.url)

    {:reply, {:ok, instance_id}, state}
  end

  @impl true
  def handle_call(:list_instances, _from, state) do
    instances =
      :ets.tab2list(@table_name)
      |> Enum.map(fn {_id, instance} -> instance end)

    {:reply, instances, state}
  end

  @impl true
  def handle_call(:next_instance, _from, state) do
    # Get all instances and filter for online only
    online_instances =
      :ets.tab2list(@table_name)
      |> Enum.filter(fn {_id, instance} -> instance.status == :online end)

    case online_instances do
      [] ->
        {:reply, {:error, :no_instances}, state}

      instances ->
        index = rem(state.round_robin_index, length(instances))
        {_id, instance} = Enum.at(instances, index)

        {:reply, {:ok, instance}, %{state | round_robin_index: index + 1}}
    end
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:health_check, state) do
    # Perform health checks on all registered instances
    instances = :ets.tab2list(@table_name)

    Logger.debug("Health check triggered for #{length(instances)} instances")

    # Capture GenServer PID before spawning tasks
    server_pid = self()

    # Check each instance asynchronously
    for {instance_id, instance} <- instances do
      Task.start(fn -> check_instance_health(server_pid, instance_id, instance) end)
    end

    schedule_health_check()
    {:noreply, state}
  end

  @impl true
  def handle_info({:health_check_result, instance_id, :ok}, state) do
    # Update instance status to online and reset failure counter
    case :ets.lookup(@table_name, instance_id) do
      [{^instance_id, instance}] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        updated = %{
          instance
          | status: :online,
            last_seen: now,
            last_health_check: now,
            health_check_failures: 0
        }

        :ets.insert(@table_name, {instance_id, updated})
        Logger.debug("Instance #{instance_id} health check: OK")

        :telemetry.execute(
          [:mcp, :discovery, :health_check, :success],
          %{},
          %{instance_id: instance_id, status: :online}
        )

        # Broadcast health check success via PubSub
        Prismatic.MCP.PubSub.broadcast_health_check(instance_id, :online)

      [] ->
        Logger.warning("Health check result for unknown instance: #{instance_id}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:health_check_result, instance_id, {:error, reason}}, state) do
    # Mark instance as offline and increment failure counter
    case :ets.lookup(@table_name, instance_id) do
      [{^instance_id, instance}] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        updated = %{
          instance
          | status: :offline,
            last_health_check: now,
            health_check_failures: instance.health_check_failures + 1
        }

        :ets.insert(@table_name, {instance_id, updated})
        Logger.warning("Instance #{instance_id} health check failed: #{inspect(reason)}")

        :telemetry.execute(
          [:mcp, :discovery, :health_check, :failure],
          %{},
          %{instance_id: instance_id, status: :offline, reason: inspect(reason)}
        )

        # Broadcast health check failure via PubSub
        Prismatic.MCP.PubSub.broadcast_health_check(instance_id, :offline, %{
          reason: inspect(reason)
        })

      [] ->
        Logger.warning("Health check result for unknown instance: #{instance_id}")
    end

    {:noreply, state}
  end

  @impl true
  def terminate(_reason, _state) do
    safe_delete_table(@table_name)
    :ok
  end

  # Private Helpers

  defp safe_delete_table(table) do
    if :ets.whereis(table) != :undefined, do: :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp check_instance_health(server_pid, instance_id, instance) do
    # Perform HTTP health check with short timeout
    result =
      case :httpc.request(:get, {String.to_charlist(instance.url), []}, [{:timeout, 5000}], []) do
        {:ok, {{_, status_code, _}, _, _}} when status_code in 200..299 ->
          :ok

        {:ok, {{_, status_code, _}, _, _}} ->
          {:error, "HTTP #{status_code}"}

        {:error, reason} ->
          {:error, reason}
      end

    # Send result back to Discovery GenServer (not the Task's own PID)
    send(server_pid, {:health_check_result, instance_id, result})
  end

  defp generate_id do
    ("mcp-" <> :crypto.strong_rand_bytes(8)) |> Base.encode16(case: :lower)
  end
end

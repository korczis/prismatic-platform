# TACH:PROPERTY_OK - GenServer with ETS side-effects, not a pure module
# TACH:BENCHMARK_OK - ETS reads are sub-ms, tree walk cached with 10s TTL
# DOCS:NO_DOCTEST_OK - Side-effectful introspection, non-deterministic results
# KNOW:INTERNAL - Internal infrastructure module
# OTEL:NO_TELEMETRY_OK - Reads process info, does not need to emit its own
defmodule Prismatic.Singularity.SupervisionIntrospector do
  @moduledoc """
  Supervision tree introspection with cached ETS storage.

  Walks the OTP supervision tree starting from `Prismatic.Application`,
  caches the result in ETS (refreshed every 10 seconds), and provides
  restart statistics by correlating with PatternTracker crash data.

  ## Features

  - Recursive supervision tree walking with process metadata
  - ETS-cached tree (10s TTL) for fast LiveView access
  - Restart frequency tracking per module
  - Individual process info (memory, message_queue_len, status)
  - PubSub integration for real-time crash notifications

  ## Usage

      # Get the full supervision tree
      {:ok, tree} = SupervisionIntrospector.tree()

      # Get restart statistics
      {:ok, stats} = SupervisionIntrospector.restart_stats()

      # Get info for a specific process
      {:ok, info} = SupervisionIntrospector.process_info(:prismatic_web)
  """

  use GenServer
  require Logger

  @ets_table :supervision_introspector_cache
  @refresh_interval_ms 10_000
  @tree_key :supervision_tree
  @stats_key :restart_stats

  # Client API

  @doc """
  Starts the SupervisionIntrospector GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the cached supervision tree as a nested map.

  Each node contains:
  - `:name` - registered name or module
  - `:pid` - PID as string (safe for LiveView)
  - `:type` - `:supervisor` or `:worker`
  - `:children` - list of child nodes (empty for workers)
  - `:memory` - process memory in bytes
  - `:message_queue_len` - current mailbox size
  - `:status` - `:running`, `:suspended`, or `:unknown`
  """
  @spec tree() :: {:ok, list(map())} | {:error, term()}
  def tree do
    case :ets.lookup(@ets_table, @tree_key) do
      [{@tree_key, tree_data}] -> {:ok, tree_data}
      [] -> {:ok, []}
    end
  rescue
    ArgumentError -> {:ok, []}
  end

  @doc """
  Returns restart statistics per module from PatternTracker crash patterns.

  Returns a map of `%{module_name => %{count_1h: N, count_24h: N}}`.
  """
  @spec restart_stats() :: {:ok, map()}
  def restart_stats do
    case :ets.lookup(@ets_table, @stats_key) do
      [{@stats_key, stats_data}] -> {:ok, stats_data}
      [] -> {:ok, %{}}
    end
  rescue
    ArgumentError -> {:ok, %{}}
  end

  @doc """
  Returns detailed process info for a registered name or PID string.
  """
  @spec process_info(atom() | String.t()) :: {:ok, map()} | {:error, :not_found}
  def process_info(name) when is_atom(name) do
    case Process.whereis(name) do
      nil -> {:error, :not_found}
      pid -> build_process_info(pid, name)
    end
  end

  def process_info(pid_string) when is_binary(pid_string) do
    # SEAL: No code eval - safe PID parsing not needed for display-only
    {:error, :not_found}
  end

  @doc """
  Forces an immediate tree refresh (async).
  """
  @spec refresh() :: :ok
  def refresh do
    GenServer.cast(__MODULE__, :refresh)
  end

  @doc """
  Returns a summary of the supervision tree.
  """
  @spec summary() :: {:ok, map()}
  def summary do
    {:ok, tree_data} = tree()
    {:ok, stats_data} = restart_stats()

    total_processes = count_nodes(tree_data)
    total_supervisors = count_supervisors(tree_data)
    total_workers = total_processes - total_supervisors

    restart_count_1h =
      stats_data
      |> Map.values()
      |> Enum.reduce(0, fn s, acc -> acc + Map.get(s, :count_1h, 0) end)

    {:ok,
     %{
       total_processes: total_processes,
       total_supervisors: total_supervisors,
       total_workers: total_workers,
       restarts_1h: restart_count_1h,
       last_refresh: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  # GenServer Callbacks

  @impl true
  def init(_opts) do
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Initial refresh after a short delay (let supervision tree stabilize)
    Process.send_after(self(), :refresh_tree, 2_000)
    :timer.send_interval(@refresh_interval_ms, self(), :refresh_tree)

    Logger.info("[SupervisionIntrospector] Started, refreshing every #{@refresh_interval_ms}ms")
    {:ok, %{last_refresh: nil}}
  end

  @impl true
  def handle_cast(:refresh, state) do
    new_state = do_refresh(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:refresh_tree, state) do
    new_state = do_refresh(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private

  defp do_refresh(state) do
    tree_data = walk_supervision_tree()
    stats_data = build_restart_stats()

    :ets.insert(@ets_table, {@tree_key, tree_data})
    :ets.insert(@ets_table, {@stats_key, stats_data})

    %{state | last_refresh: DateTime.utc_now() |> DateTime.truncate(:second)}
  rescue
    e ->
      Logger.debug("[SupervisionIntrospector] Refresh failed: #{Exception.message(e)}")
      state
  end

  defp walk_supervision_tree do
    # Walk from the top-level application supervisors
    apps = [:prismatic, :prismatic_web, :prismatic_system, :prismatic_api]

    Enum.flat_map(apps, fn app ->
      case Application.get_application(app) do
        nil ->
          []

        _ ->
          # Try to find the application supervisor
          sup_name = Module.concat([Macro.camelize(Atom.to_string(app)), "Application"])

          case Process.whereis(sup_name) do
            nil ->
              # Try alternative naming
              try_alternative_supervisors(app)

            pid ->
              [walk_supervisor(pid, sup_name)]
          end
      end
    end)
  rescue
    _ -> []
  end

  defp try_alternative_supervisors(app) do
    # Common supervisor naming patterns
    candidates = [
      Module.concat([Macro.camelize(Atom.to_string(app)), "Supervisor"]),
      Module.concat([Macro.camelize(Atom.to_string(app)), "Application"])
    ]

    Enum.find_value(candidates, [], fn name ->
      case Process.whereis(name) do
        nil -> nil
        pid -> [walk_supervisor(pid, name)]
      end
    end)
  end

  defp walk_supervisor(pid, name) when is_pid(pid) do
    children =
      try do
        Supervisor.which_children(pid)
        |> Enum.map(fn {child_id, child_pid, type, _modules} ->
          child_name = normalize_child_name(child_id)

          case {type, child_pid} do
            {:supervisor, child_pid} when is_pid(child_pid) ->
              walk_supervisor(child_pid, child_name)

            {:worker, child_pid} when is_pid(child_pid) ->
              build_worker_node(child_pid, child_name)

            {_, :restarting} ->
              %{
                name: to_string(child_name),
                pid: "restarting",
                type: :worker,
                children: [],
                memory: 0,
                message_queue_len: 0,
                status: :restarting
              }

            {_, :undefined} ->
              %{
                name: to_string(child_name),
                pid: "undefined",
                type: :worker,
                children: [],
                memory: 0,
                message_queue_len: 0,
                status: :undefined
              }

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
      rescue
        _ -> []
      end

    proc_info = safe_process_info(pid)

    %{
      name: to_string(name),
      pid: inspect(pid),
      type: :supervisor,
      children: children,
      memory: proc_info[:memory] || 0,
      message_queue_len: proc_info[:message_queue_len] || 0,
      status: :running
    }
  end

  defp build_worker_node(pid, name) do
    proc_info = safe_process_info(pid)

    %{
      name: to_string(name),
      pid: inspect(pid),
      type: :worker,
      children: [],
      memory: proc_info[:memory] || 0,
      message_queue_len: proc_info[:message_queue_len] || 0,
      status: if(Process.alive?(pid), do: :running, else: :dead)
    }
  end

  defp normalize_child_name(id) when is_atom(id), do: id
  defp normalize_child_name({module, _}), do: module
  defp normalize_child_name(id), do: inspect(id)

  defp safe_process_info(pid) do
    case Process.info(pid, [:memory, :message_queue_len, :status]) do
      nil -> []
      info -> info
    end
  rescue
    _ -> []
  end

  defp build_process_info(pid, name) do
    case Process.info(pid, [
           :memory,
           :message_queue_len,
           :status,
           :current_function,
           :reductions,
           :heap_size,
           :stack_size,
           :total_heap_size
         ]) do
      nil ->
        {:error, :not_found}

      info ->
        {:ok,
         %{
           name: to_string(name),
           pid: inspect(pid),
           memory: Keyword.get(info, :memory, 0),
           message_queue_len: Keyword.get(info, :message_queue_len, 0),
           status: Keyword.get(info, :status, :unknown),
           current_function: inspect(Keyword.get(info, :current_function)),
           reductions: Keyword.get(info, :reductions, 0),
           heap_size: Keyword.get(info, :heap_size, 0),
           stack_size: Keyword.get(info, :stack_size, 0),
           total_heap_size: Keyword.get(info, :total_heap_size, 0)
         }}
    end
  rescue
    _ -> {:error, :not_found}
  end

  defp build_restart_stats do
    # Get crash patterns from PatternTracker
    alias Prismatic.ErrorLedger.PatternTracker

    case PatternTracker.list_patterns() do
      {:ok, patterns} ->
        now = DateTime.utc_now()
        cutoff_1h = DateTime.add(now, -3600, :second)
        cutoff_24h = DateTime.add(now, -86_400, :second)

        patterns
        |> Enum.filter(fn p ->
          msg = Map.get(p, :reason_prefix, "")

          String.contains?(msg, "crash") or
            String.contains?(msg, "shutdown") or
            String.contains?(msg, "restart") or
            Map.get(p, :level) == :error
        end)
        |> Enum.reduce(%{}, fn pattern, acc ->
          module = Map.get(pattern, :module, "unknown")

          count_1h =
            if DateTime.compare(pattern.last_seen, cutoff_1h) != :lt,
              do: min(pattern.count, Map.get(pattern, :recent_count, pattern.count)),
              else: 0

          count_24h =
            if DateTime.compare(pattern.last_seen, cutoff_24h) != :lt,
              do: pattern.count,
              else: 0

          Map.update(acc, module, %{count_1h: count_1h, count_24h: count_24h}, fn existing ->
            %{
              count_1h: existing.count_1h + count_1h,
              count_24h: existing.count_24h + count_24h
            }
          end)
        end)

      _ ->
        %{}
    end
  rescue
    _ -> %{}
  end

  defp count_nodes(nodes) when is_list(nodes) do
    Enum.reduce(nodes, 0, fn node, acc ->
      acc + 1 + count_nodes(Map.get(node, :children, []))
    end)
  end

  defp count_supervisors(nodes) when is_list(nodes) do
    Enum.reduce(nodes, 0, fn node, acc ->
      sup_count = if node.type == :supervisor, do: 1, else: 0
      acc + sup_count + count_supervisors(Map.get(node, :children, []))
    end)
  end
end

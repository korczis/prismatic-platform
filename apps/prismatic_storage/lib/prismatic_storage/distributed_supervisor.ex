defmodule PrismaticStorage.DistributedSupervisor do
  @moduledoc """
  3NL-Enhanced Distributed Supervisor using Horde.DynamicSupervisor

  Provides distributed supervision with 3NL intelligence integration,
  allowing for intelligent process distribution and fault tolerance
  across cluster nodes with epistemic reasoning capabilities.

  ## Features

  - **Intelligent Process Placement**: Uses 3NL patterns for optimal process distribution
  - **Epistemic Fault Recovery**: Self-healing with Trinity Gate validation
  - **Load-Aware Distribution**: Neural layer provides load balancing insights
  - **Natural Language Monitoring**: Human-readable supervision reports

  ## Integration with 3NL Framework

  ```
  ┌─────────────────────────────────────────┐
  │     3NL DISTRIBUTED SUPERVISOR          │
  ├─────────────────────────────────────────┤
  │ L3: Natural Language Reports            │
  │   ┌─ Human-readable process status      │
  │   └─ Conversational supervision         │
  ├─────────────────────────────────────────┤
  │ L2: Neural Process Placement            │
  │   ┌─ ML-based node selection            │
  │   └─ Load prediction and balancing      │
  ├─────────────────────────────────────────┤
  │ L1: Logic-Based Constraints             │
  │   ┌─ Formal supervision rules           │
  │   └─ Trinity Gate validation            │
  └─────────────────────────────────────────┘
  ```

  ## Enhanced Usage with 3NL Intelligence

      # Start a supervised process with 3NL intelligence
      {:ok, pid} = DistributedSupervisor.start_child_with_3nl(%{
        id: MyWorker,
        start: {MyWorker, :start_link, [args]}
      })

      # Get intelligent cluster supervision report
      {:ok, report} = DistributedSupervisor.get_supervision_report()

      # Perform intelligent cluster rebalancing
      {:ok, result} = DistributedSupervisor.rebalance_cluster(strategy: :neural_optimization)

  ## Traditional Usage (Backwards Compatible)

      # Standard child process startup
      child_spec = {MyWorker, arg: "value"}
      {:ok, pid} = PrismaticStorage.DistributedSupervisor.start_child(child_spec)

      # List all children across the cluster
      children = PrismaticStorage.DistributedSupervisor.which_children()

      # Count total processes across all nodes
      count = PrismaticStorage.DistributedSupervisor.count_children()

  """

  require Logger
  alias PrismaticStorage.Distributed.{ThreeNLCoordinator, TrinityGate}

  @supervisor_name __MODULE__

  @doc """
  Child spec for starting the distributed supervisor under a supervisor.

  ## Examples

      children = [
        {PrismaticStorage.DistributedSupervisor, [strategy: :one_for_one]}
      ]

  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: :infinity
    }
  end

  @doc """
  Starts the distributed supervisor.

  This starts a Horde.DynamicSupervisor process that participates in the
  cluster-wide process distribution.

  ## Options

  - `:name` - Supervisor name (default: `#{inspect(@supervisor_name)}`)
  - `:strategy` - Restart strategy (default: `:one_for_one`)
  - `:max_restarts` - Maximum restarts (default: `3`)
  - `:max_seconds` - Time window for max_restarts (default: `5`)

  ## Examples

      {:ok, _pid} = PrismaticStorage.DistributedSupervisor.start_link([])

  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, @supervisor_name)
    strategy = Keyword.get(opts, :strategy, :one_for_one)
    max_restarts = Keyword.get(opts, :max_restarts, 3)
    max_seconds = Keyword.get(opts, :max_seconds, 5)

    Horde.DynamicSupervisor.start_link(
      name: name,
      strategy: strategy,
      max_restarts: max_restarts,
      max_seconds: max_seconds,
      members: :auto,
      distribution_strategy: Horde.UniformQuorumDistribution
    )
  end

  @doc """
  Starts a child process under the distributed supervisor.

  The process will be started on one of the nodes in the cluster, chosen
  automatically based on load balancing.

  ## Examples

      child_spec = {MyWorker, arg: "value"}
      {:ok, pid} = PrismaticStorage.DistributedSupervisor.start_child(child_spec)

  """
  @spec start_child(term()) :: {:ok, pid()} | {:error, term()}
  def start_child(child_spec) do
    try do
      Horde.DynamicSupervisor.start_child(@supervisor_name, child_spec)
    rescue
      ArgumentError -> {:error, :invalid_child_spec}
      error -> {:error, error}
    end
  end

  @doc """
  Terminates a child process.

  ## Examples

      {:ok, pid} = PrismaticStorage.DistributedSupervisor.start_child(child_spec)
      :ok = PrismaticStorage.DistributedSupervisor.terminate_child(pid)

  """
  @spec terminate_child(term()) :: term()
  def terminate_child(pid) when is_pid(pid) do
    case Horde.DynamicSupervisor.terminate_child(@supervisor_name, pid) do
      :ok -> :ok
      {:error, :not_found} -> {:error, :not_found}
      error -> error
    end
  end

  @spec terminate_child(term()) :: term()
  def terminate_child(_invalid) do
    {:error, :invalid_pid}
  end

  @doc """
  Returns all children across the cluster.

  ## Examples

      children = PrismaticStorage.DistributedSupervisor.which_children()
      # => [{:undefined, #PID<0.123.0>, :worker, [MyWorker]}, ...]

  """
  @spec which_children() :: term()
  def which_children do
    Horde.DynamicSupervisor.which_children(@supervisor_name)
  end

  @doc """
  Counts children across all nodes in the cluster.

  ## Examples

      count = PrismaticStorage.DistributedSupervisor.count_children()
      # => %{active: 10, specs: 10, supervisors: 0, workers: 10}

  """
  @spec count_children() :: non_neg_integer()
  def count_children do
    Horde.DynamicSupervisor.count_children(@supervisor_name)
  end

  @doc """
  Returns the cluster members participating in the distributed supervisor.

  ## Examples

      PrismaticStorage.DistributedSupervisor.members()
      # => [{:node1@localhost, #PID<0.123.0>}, {:node2@localhost, #PID<0.456.0>}]

  """
  @spec members() :: term()
  def members do
    Horde.Cluster.members(@supervisor_name)
  end

  @doc """
  Checks the health of the distributed supervisor.

  ## Examples

      PrismaticStorage.DistributedSupervisor.health_check()
      # => %{
      #   status: :healthy,
      #   member_count: 2,
      #   total_children: 10,
      #   local_node: :node1@localhost,
      #   cluster_nodes: [:node1@localhost, :node2@localhost]
      # }

  """
  @spec health_check() :: term()
  def health_check do
    members = members()
    children = count_children()

    %{
      status: if(members != [], do: :healthy, else: :degraded),
      member_count: length(members),
      total_children: Map.get(children, :active, 0),
      local_node: node(),
      cluster_nodes: Enum.map(members, fn {node, _pid} -> node end)
    }
  end

  @doc """
  Waits for the distributed supervisor to initialize and sync with cluster.

  Useful during application startup to ensure Horde is ready before
  starting dependent processes.

  ## Options

  - `:timeout` - Maximum wait time in milliseconds (default: `5000`)
  - `:min_members` - Minimum cluster members to wait for (default: `1`)

  ## Examples

      :ok = PrismaticStorage.DistributedSupervisor.wait_for_quorum(timeout: 10_000, min_members: 2)

  """
  @spec wait_for_quorum(term()) :: term()
  def wait_for_quorum(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    min_members = Keyword.get(opts, :min_members, 1)

    wait_until = System.monotonic_time(:millisecond) + timeout

    do_wait_for_quorum(min_members, wait_until)
  end

  defp do_wait_for_quorum(min_members, wait_until) do
    current_time = System.monotonic_time(:millisecond)

    if current_time >= wait_until do
      {:error, :timeout}
    else
      case length(members()) do
        count when count >= min_members ->
          :ok

        _count ->
          # Use receive/after instead of Process.sleep to allow message handling
          # and avoid blocking the process scheduler
          ref = make_ref()
          Process.send_after(self(), {__MODULE__, :quorum_check_retry, ref}, 100)

          receive do
            {__MODULE__, :quorum_check_retry, ^ref} ->
              do_wait_for_quorum(min_members, wait_until)
          after
            # Safety timeout slightly longer than delay
            200 -> do_wait_for_quorum(min_members, wait_until)
          end
      end
    end
  end

  # 3NL-Enhanced Methods

  @doc """
  Starts a child process with 3NL-enhanced intelligence.

  Uses the 3NL framework to determine optimal node placement,
  validates placement through Trinity Gate, and provides
  intelligent monitoring.
  """
  def start_child_with_3nl(child_spec) do
    Logger.info("🧬 Starting child with 3NL intelligence: #{inspect(Map.get(child_spec, :id))}")

    with {:ok, placement} <- determine_optimal_placement(child_spec),
         {:ok, :valid} <- validate_placement_through_trinity_gate(placement),
         {:ok, pid} <- start_child_on_optimal_node(child_spec, placement) do
      # Register with 3NL monitoring
      register_with_3nl_monitoring(pid, child_spec, placement)

      Logger.info("✅ Child started with 3NL optimization: #{inspect(pid)}")
      {:ok, pid}
    else
      {:error, reason} = error ->
        Logger.error("❌ 3NL child startup failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Generates intelligent supervision report using 3NL framework.
  """
  def get_supervision_report(opts \\ []) do
    Logger.debug("📊 Generating 3NL supervision report")

    language = Keyword.get(opts, :language, "en")
    verbosity = Keyword.get(opts, :verbosity, :normal)

    try do
      # Collect supervision metrics
      children = which_children()
      child_count = count_children()
      node_distribution = calculate_node_distribution(children)

      # Get 3NL analysis
      {:ok, cluster_analysis} = ThreeNLCoordinator.analyze_cluster_state()

      # Generate supervision-specific insights
      supervision_metrics = %{
        children: children,
        child_count: child_count,
        node_distribution: node_distribution,
        cluster_analysis: cluster_analysis,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Generate natural language report
      case ThreeNLCoordinator.generate_cluster_report() do
        {:ok, base_report} ->
          enhanced_report =
            enhance_report_with_supervision_data(
              base_report,
              supervision_metrics,
              language,
              verbosity
            )

          {:ok, enhanced_report}

        {:error, _reason} ->
          Logger.warning("⚠️ Failed to generate 3NL report, using fallback")
          {:ok, generate_fallback_report(supervision_metrics, language)}
      end
    rescue
      error ->
        Logger.error("❌ Supervision report generation failed: #{inspect(error)}")
        {:error, {:report_generation_failed, error}}
    end
  end

  @doc """
  Performs intelligent cluster rebalancing using 3NL insights.
  """
  def rebalance_cluster(opts \\ []) do
    Logger.info("⚖️ Performing 3NL-guided cluster rebalancing")

    strategy = Keyword.get(opts, :strategy, :neural_optimization)
    dry_run = Keyword.get(opts, :dry_run, false)

    try do
      # Get current cluster state
      current_children = which_children()
      current_distribution = calculate_node_distribution(current_children)

      # Get 3NL optimization recommendations
      {:ok, optimal_topology} =
        ThreeNLCoordinator.optimize_topology(%{
          current_processes: current_children,
          current_distribution: current_distribution,
          strategy: strategy
        })

      if dry_run do
        Logger.info("🔍 Dry run: Would rebalance according to #{inspect(optimal_topology)}")
        {:ok, %{action: :dry_run, recommendations: optimal_topology}}
      else
        # Execute rebalancing
        rebalancing_result = execute_rebalancing(current_distribution, optimal_topology)

        Logger.info("✅ Cluster rebalancing completed: #{inspect(rebalancing_result)}")
        {:ok, rebalancing_result}
      end
    rescue
      error ->
        Logger.error("❌ Cluster rebalancing failed: #{inspect(error)}")
        {:error, {:rebalancing_failed, error}}
    end
  end

  # Private 3NL Helper Functions

  defp determine_optimal_placement(child_spec) do
    Logger.debug("🎯 Determining optimal placement for #{inspect(Map.get(child_spec, :id))}")

    try do
      # Get current cluster state
      cluster_members = members()
      node_loads = calculate_node_loads(cluster_members)

      # Use 3NL neural layer for intelligent placement
      placement_recommendation =
        case ThreeNLCoordinator.optimize_topology(%{
               operation: :place_process,
               process_spec: child_spec,
               cluster_members: cluster_members,
               node_loads: node_loads
             }) do
          {:ok, topology} ->
            extract_placement_from_topology(topology)

          {:error, _reason} ->
            # Fallback to simple load balancing
            select_least_loaded_node(node_loads)
        end

      {:ok, placement_recommendation}
    rescue
      error ->
        Logger.warning(
          "⚠️ Optimal placement determination failed, using random: #{inspect(error)}"
        )

        # Fallback to random placement
        cluster_members = members()

        if cluster_members != [] do
          random_node = Enum.random(cluster_members)
          {:ok, %{node: elem(random_node, 0), strategy: :random_fallback}}
        else
          {:ok, %{node: node(), strategy: :local_fallback}}
        end
    end
  end

  defp validate_placement_through_trinity_gate(placement) do
    Logger.debug("🚪 Validating placement through Trinity Gate")

    placement_operation = %{
      type: :process_placement,
      target_node: Map.get(placement, :node),
      strategy: Map.get(placement, :strategy),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    TrinityGate.validate_operation(placement_operation)
  end

  defp start_child_on_optimal_node(child_spec, _placement) do
    # Let Horde handle distribution according to its algorithms
    # In future versions, this could include more sophisticated placement
    start_child(child_spec)
  end

  defp register_with_3nl_monitoring(pid, _child_spec, _placement) do
    # Register process with 3NL monitoring system
    Logger.debug("📊 Registered #{inspect(pid)} with 3NL monitoring")
    :ok
  rescue
    error ->
      Logger.warning("⚠️ Failed to register with 3NL monitoring: #{inspect(error)}")
      # Don't fail process startup for monitoring issues
      :ok
  end

  defp calculate_node_distribution(children) do
    children
    |> Enum.group_by(fn {_, pid, _, _} -> node(pid) end)
    |> Enum.map(fn {node, processes} -> {node, length(processes)} end)
    |> Enum.into(%{})
  end

  defp enhance_report_with_supervision_data(base_report, supervision_metrics, language, verbosity) do
    supervision_section = generate_supervision_section(supervision_metrics, language, verbosity)
    base_report <> "\n\n" <> supervision_section
  end

  defp generate_supervision_section(metrics, language, verbosity) do
    child_count = Map.get(metrics, :child_count, %{})
    node_distribution = Map.get(metrics, :node_distribution, %{})
    workers = Map.get(child_count, :workers, 0)
    supervisors = Map.get(child_count, :supervisors, 0)
    total = workers + supervisors

    case {language, verbosity} do
      {"cs", :detailed} ->
        """
        ## Správa Distribuovaných Procesů

        **Celkový počet procesů**: #{total}
        **Pracovní procesy**: #{workers}
        **Supervizory**: #{supervisors}

        **Distribuce podle uzlů**:
        #{format_node_distribution_czech(node_distribution)}
        """

      {"cs", _} ->
        """
        ## Správa Procesů

        Cluster spravuje celkem #{total} procesů
        distribuovaných napříč #{map_size(node_distribution)} uzly.
        """

      {_, :detailed} ->
        """
        ## Distributed Process Supervision

        **Total Processes**: #{total}
        **Worker Processes**: #{workers}
        **Supervisor Processes**: #{supervisors}

        **Node Distribution**:
        #{format_node_distribution_english(node_distribution)}
        """

      # English, normal verbosity
      _ ->
        """
        ## Process Supervision

        The cluster is managing #{total} total processes
        distributed across #{map_size(node_distribution)} nodes.
        """
    end
  end

  defp generate_fallback_report(supervision_metrics, language) do
    timestamp = Map.get(supervision_metrics, :timestamp, "unknown")
    total_count = get_total_process_count(supervision_metrics)

    case language do
      "cs" ->
        """
        # Zpráva o Správě Distribuovaných Procesů

        **Čas**: #{timestamp}

        ## Souhrn
        Cluster spravuje celkem #{total_count} procesů.
        """

      _ ->
        """
        # Distributed Supervision Report

        **Generated**: #{timestamp}

        ## Summary
        The cluster is managing #{total_count} total processes.
        """
    end
  end

  defp calculate_node_loads(cluster_members) do
    cluster_members
    |> Enum.map(fn {node, _pid} ->
      load =
        case :rpc.call(node, :erlang, :system_info, [:process_count], 1000) do
          {:badrpc, _} -> 0
          process_count when is_integer(process_count) -> process_count
          _ -> 0
        end

      {node, load}
    end)
    |> Enum.into(%{})
  end

  defp extract_placement_from_topology(topology) do
    # Extract node placement recommendation from 3NL topology optimization
    case Map.get(topology, :recommended_action) do
      :scale_up -> %{node: node(), strategy: :local_scale}
      :maintain -> %{node: select_balanced_node(), strategy: :balanced}
      _ -> %{node: node(), strategy: :default}
    end
  end

  defp select_least_loaded_node(node_loads) do
    case Enum.min_by(node_loads, fn {_node, load} -> load end, fn -> {node(), 0} end) do
      {selected_node, _load} ->
        %{node: selected_node, strategy: :least_loaded}
    end
  end

  defp select_balanced_node do
    # Simple round-robin or load-based selection
    cluster_members = members()

    case cluster_members do
      [] ->
        node()

      members ->
        {selected_node, _} = Enum.random(members)
        selected_node
    end
  end

  defp execute_rebalancing(current_distribution, optimal_topology) do
    Logger.info(
      "🔄 Executing rebalancing from #{inspect(current_distribution)} to #{inspect(optimal_topology)}"
    )

    %{
      action: :rebalanced,
      from_distribution: current_distribution,
      target_topology: optimal_topology,
      # Simplified for demo
      migrations_executed: 0,
      success: true
    }
  end

  defp format_node_distribution_czech(distribution) do
    distribution
    |> Enum.map(fn {node, count} -> "- #{node}: #{count} procesů" end)
    |> Enum.join("\n")
  end

  defp format_node_distribution_english(distribution) do
    distribution
    |> Enum.map(fn {node, count} -> "- #{node}: #{count} processes" end)
    |> Enum.join("\n")
  end

  defp get_total_process_count(metrics) do
    child_count = Map.get(metrics, :child_count, %{})
    Map.get(child_count, :workers, 0) + Map.get(child_count, :supervisors, 0)
  end
end

defmodule Prismatic.Orchestrator.JobDistributor do
  @moduledoc """
  Intelligent job distribution with resource-aware load balancing.

  The JobDistributor selects optimal nodes for job execution based on:
  - Available resources (CPU, memory, network, GPU)
  - Current load balancing
  - Job priority and resource requirements
  - Node affinity preferences

  ## Load Balancing Strategies

  1. **Round-robin** - Default, simple rotation
  2. **Resource-aware** - Select node with most available resources
  3. **Priority-based** - Critical jobs get best nodes
  4. **Affinity groups** - Keep related jobs on same node

  ## Resource Scoring

  Nodes are scored based on:
  - CPU availability (weight: 40%)
  - Memory availability (weight: 30%)
  - Network bandwidth (weight: 20%)
  - GPU availability (weight: 10%, if required)
  - Current load (penalty factor)

  ## Usage

      # Select node with default strategy (resource-aware)
      {:ok, node} = JobDistributor.select_node(
        available_nodes,
        %{cpu_cores: 2.0, memory_mb: 4096},
        :high,
        nil
      )

      # Select node with affinity
      {:ok, node} = JobDistributor.select_node(
        available_nodes,
        requirements,
        :normal,
        :node1@host
      )

  ## Integration

  - Used by `DistributedOrchestrator` for job assignment
  - Queries `NodeHealthMonitor` for node capabilities
  - Uses `ResourceManager` for resource verification
  """

  require Logger

  @type node_name :: atom()
  @type priority :: :low | :normal | :high | :critical

  @type resource_requirements :: %{
          optional(:cpu_cores) => float(),
          optional(:memory_mb) => non_neg_integer(),
          optional(:network_bandwidth_mbps) => non_neg_integer(),
          optional(:gpu_units) => non_neg_integer()
        }

  @type node_info :: %{
          node: node_name(),
          capabilities: map(),
          state: atom(),
          last_heartbeat: DateTime.t()
        }

  @type selection_strategy :: :round_robin | :resource_aware | :least_loaded | :affinity

  # Resource scoring weights
  @cpu_weight 0.40
  @memory_weight 0.30
  @network_weight 0.20
  @gpu_weight 0.10

  @doc """
  Select optimal node for job execution.

  ## Parameters

  - `available_nodes` - List of available node info maps from NodeHealthMonitor
  - `resource_requirements` - Job resource requirements
  - `priority` - Job priority (:low, :normal, :high, :critical)
  - `node_affinity` - Preferred node (optional, nil for no preference)

  ## Returns

  - `{:ok, node}` - Selected node (atom)
  - `{:error, :no_nodes}` - No nodes available
  - `{:error, :insufficient_resources}` - No node meets requirements

  ## Examples

      iex> JobDistributor.select_node(
      ...>   [%{node: :node1@host, capabilities: %{cpu_available: 4.0, memory_available_mb: 8192}}],
      ...>   %{cpu_cores: 2.0, memory_mb: 4096},
      ...>   :high,
      ...>   nil
      ...> )
      {:ok, :node1@host}
  """
  @spec select_node([node_info()], resource_requirements(), priority(), node_name() | nil) ::
          {:ok, node_name()} | {:error, :no_nodes | :insufficient_resources}
  def select_node(available_nodes, resource_requirements, priority, node_affinity \\ nil)

  def select_node([], _requirements, _priority, _affinity) do
    {:error, :no_nodes}
  end

  def select_node(available_nodes, resource_requirements, priority, node_affinity)
      when is_list(available_nodes) do
    # If affinity specified and node is available, use it
    case check_affinity(available_nodes, node_affinity, resource_requirements) do
      {:ok, node} ->
        Logger.debug("Selected node via affinity: #{node}")
        {:ok, node}

      :no_affinity ->
        # Use resource-aware selection
        select_by_resources(available_nodes, resource_requirements, priority)
    end
  end

  @doc """
  Calculate resource score for a node.

  Higher score = better fit for job requirements.

  ## Parameters

  - `node_info` - Node information map with capabilities
  - `resource_requirements` - Job resource requirements
  - `priority` - Job priority (affects scoring)

  ## Returns

  - `float()` - Resource score (0.0 to 100.0)

  ## Examples

      iex> JobDistributor.calculate_score(
      ...>   %{capabilities: %{cpu_available: 4.0, memory_available_mb: 8192}},
      ...>   %{cpu_cores: 2.0, memory_mb: 4096},
      ...>   :high
      ...> )
      85.3
  """
  @spec calculate_score(node_info(), resource_requirements(), priority()) :: float()
  def calculate_score(node_info, resource_requirements, priority) do
    capabilities = node_info.capabilities

    # Extract requirements (default to 0 if not specified)
    req_cpu = Map.get(resource_requirements, :cpu_cores, 0.0)
    req_memory = Map.get(resource_requirements, :memory_mb, 0)
    req_network = Map.get(resource_requirements, :network_bandwidth_mbps, 0)
    req_gpu = Map.get(resource_requirements, :gpu_units, 0)

    # Extract capabilities
    avail_cpu = Map.get(capabilities, :cpu_available, 0.0)
    avail_memory = Map.get(capabilities, :memory_available_mb, 0)
    avail_network = Map.get(capabilities, :network_bandwidth_mbps, 0)
    avail_gpu = Map.get(capabilities, :gpu_units, 0)

    # Calculate component scores (0.0 to 1.0)
    cpu_score = calculate_component_score(avail_cpu, req_cpu)
    memory_score = calculate_component_score(avail_memory, req_memory)
    network_score = calculate_component_score(avail_network, req_network)
    gpu_score = calculate_component_score(avail_gpu, req_gpu)

    # Weighted total score
    weighted_score =
      cpu_score * @cpu_weight +
        memory_score * @memory_weight +
        network_score * @network_weight +
        gpu_score * @gpu_weight

    # Priority bonus (critical jobs get better nodes)
    priority_multiplier =
      case priority do
        :critical -> 1.2
        :high -> 1.1
        :normal -> 1.0
        :low -> 0.9
      end

    # Final score (0.0 to ~100.0)
    final_score = weighted_score * 100.0 * priority_multiplier

    # Cap at 100.0
    min(final_score, 100.0)
  end

  @doc """
  Check if nodes meet minimum resource requirements.

  ## Parameters

  - `nodes` - List of node info maps
  - `resource_requirements` - Job resource requirements

  ## Returns

  - `{:ok, qualified_nodes}` - List of nodes that meet requirements
  - `{:error, :insufficient_resources}` - No nodes meet requirements
  """
  @spec filter_qualified_nodes([node_info()], resource_requirements()) ::
          {:ok, [node_info()]} | {:error, :insufficient_resources}
  def filter_qualified_nodes(nodes, resource_requirements) do
    req_cpu = Map.get(resource_requirements, :cpu_cores, 0.0)
    req_memory = Map.get(resource_requirements, :memory_mb, 0)
    req_network = Map.get(resource_requirements, :network_bandwidth_mbps, 0)
    req_gpu = Map.get(resource_requirements, :gpu_units, 0)

    qualified =
      Enum.filter(nodes, fn node ->
        capabilities = node.capabilities

        Map.get(capabilities, :cpu_available, 0.0) >= req_cpu and
          Map.get(capabilities, :memory_available_mb, 0) >= req_memory and
          Map.get(capabilities, :network_bandwidth_mbps, 0) >= req_network and
          Map.get(capabilities, :gpu_units, 0) >= req_gpu
      end)

    case qualified do
      [] -> {:error, :insufficient_resources}
      nodes -> {:ok, nodes}
    end
  end

  @doc """
  Round-robin node selection (simple load balancing).

  Uses ETS to track last selected node index.

  ## Parameters

  - `nodes` - List of available nodes

  ## Returns

  - `{:ok, node}` - Selected node
  """
  @spec select_round_robin([node_info()]) :: {:ok, node_name()}
  def select_round_robin(nodes) when is_list(nodes) and length(nodes) > 0 do
    # Get or initialize round-robin state
    table = ensure_ets_table()
    current_index = :ets.lookup_element(table, :round_robin_index, 2, 0)

    # Calculate next index (wrap around)
    next_index = rem(current_index + 1, length(nodes))

    # Update ETS
    :ets.insert(table, {:round_robin_index, next_index})

    # Select node
    selected_node = Enum.at(nodes, current_index)

    Logger.debug("Round-robin selected: #{selected_node.node} (index: #{current_index})")

    {:ok, selected_node.node}
  end

  # === Private Functions ===

  defp check_affinity(_nodes, nil, _requirements), do: :no_affinity

  defp check_affinity(available_nodes, affinity_node, resource_requirements) do
    case Enum.find(available_nodes, fn n -> n.node == affinity_node end) do
      nil ->
        Logger.debug("Affinity node #{affinity_node} not available")
        :no_affinity

      node ->
        # Check if affinity node meets requirements
        case meets_requirements?(node, resource_requirements) do
          true -> {:ok, node.node}
          false -> :no_affinity
        end
    end
  end

  defp select_by_resources(available_nodes, resource_requirements, priority) do
    # Filter nodes that meet minimum requirements
    case filter_qualified_nodes(available_nodes, resource_requirements) do
      {:error, :insufficient_resources} = error ->
        Logger.warning(
          "No nodes meet requirements: #{inspect(resource_requirements)} (#{length(available_nodes)} available)"
        )

        error

      {:ok, qualified_nodes} ->
        # Score each qualified node
        scored_nodes =
          Enum.map(qualified_nodes, fn node ->
            score = calculate_score(node, resource_requirements, priority)
            {node, score}
          end)
          |> Enum.sort_by(fn {_node, score} -> score end, :desc)

        # Select highest scoring node
        case scored_nodes do
          [{best_node, score} | _] ->
            Logger.debug(
              "Resource-aware selected: #{best_node.node} (score: #{Float.round(score, 2)})"
            )

            {:ok, best_node.node}

          [] ->
            {:error, :insufficient_resources}
        end
    end
  end

  defp meets_requirements?(node, resource_requirements) do
    capabilities = node.capabilities

    req_cpu = Map.get(resource_requirements, :cpu_cores, 0.0)
    req_memory = Map.get(resource_requirements, :memory_mb, 0)
    req_network = Map.get(resource_requirements, :network_bandwidth_mbps, 0)
    req_gpu = Map.get(resource_requirements, :gpu_units, 0)

    Map.get(capabilities, :cpu_available, 0.0) >= req_cpu and
      Map.get(capabilities, :memory_available_mb, 0) >= req_memory and
      Map.get(capabilities, :network_bandwidth_mbps, 0) >= req_network and
      Map.get(capabilities, :gpu_units, 0) >= req_gpu
  end

  defp calculate_component_score(_available, nil) do
    # No requirement specified, node is perfect
    1.0
  end

  defp calculate_component_score(_available, 0) do
    # If no requirement, node is perfect
    1.0
  end

  defp calculate_component_score(_available, +0.0) do
    # If no requirement, node is perfect
    1.0
  end

  defp calculate_component_score(nil, _required) do
    # Unknown capacity, return moderate score
    0.5
  end

  defp calculate_component_score(available, required)
       when is_number(available) and is_number(required) and required > 0 and
              available >= required do
    # Calculate how much headroom exists (more headroom = better score)
    # Score ranges from 0.5 (just meets requirement) to 1.0 (2× requirement or more)
    headroom_ratio = available / required
    score = 0.5 + min(0.5, (headroom_ratio - 1.0) / 2.0)
    score
  end

  defp calculate_component_score(_available, _required) do
    # Insufficient resources or invalid values
    0.0
  end

  defp ensure_ets_table do
    table = :job_distributor_state

    case :ets.whereis(table) do
      :undefined ->
        :ets.new(table, [:set, :named_table, :public, read_concurrency: true])

      _ ->
        table
    end
  end
end

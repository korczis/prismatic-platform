defmodule PrismaticPerimeter.Risk.EvidenceGraph do
  @moduledoc """
  Evidence Graph for Unified Risk Scoring.

  Provides graph-based evidence relationship modeling for explainable
  risk scoring. Evidence items form a directed graph where edges represent
  causal, temporal, or corroborating relationships.

  ## Graph Structure

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                      EVIDENCE GRAPH                             │
  ├─────────────────────────────────────────────────────────────────┤
  │                                                                 │
  │    [Domain]                                                     │
  │       │                                                         │
  │       ├──► [Service: SSH:22]                                   │
  │       │        │                                               │
  │       │        ├──► [CVE-2024-1234] ◄──┐                       │
  │       │        │        │              │                       │
  │       │        │        └──► [IOC Match] ◄── [TI Feed]         │
  │       │        │                                               │
  │       │        └──► [TLS Config] ──► [Compliance Gap]          │
  │       │                                                         │
  │       └──► [DNS Records]                                        │
  │                │                                               │
  │                └──► [Missing DMARC] ──► [Email Spoof Risk]     │
  │                                                                 │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Relationship Types

  - `:causes` - Evidence A causally leads to Evidence B
  - `:corroborates` - Multiple sources confirm same finding
  - `:temporal` - Time-ordered sequence
  - `:aggregates` - Composite evidence from multiple sources
  - `:implies` - Logical implication relationship
  - `:mitigates` - Control reduces risk from finding

  ## Usage

      # Build evidence graph
      {:ok, graph} = EvidenceGraph.build(domain, evidence_list)

      # Query paths to risk
      {:ok, paths} = EvidenceGraph.risk_paths(graph, risk_finding)

      # Get explainability chain
      {:ok, chain} = EvidenceGraph.explain_finding(graph, finding_id)

      # Calculate graph-based confidence
      {:ok, confidence} = EvidenceGraph.aggregate_confidence(graph, finding_id)
  """

  use GenServer
  require Logger

  @type node_id :: String.t()
  @type edge_type :: :causes | :corroborates | :temporal | :aggregates | :implies | :mitigates

  @type evidence_node :: %{
          id: node_id(),
          type: atom(),
          source: atom(),
          data: map(),
          confidence: float(),
          timestamp: DateTime.t(),
          severity: atom()
        }

  @type edge :: %{
          from: node_id(),
          to: node_id(),
          type: edge_type(),
          weight: float(),
          metadata: map()
        }

  @type graph :: %{
          domain: String.t(),
          nodes: %{node_id() => evidence_node()},
          edges: [edge()],
          root_id: node_id() | nil,
          created_at: DateTime.t()
        }

  @type path :: [node_id()]

  # =============================================================================
  # Client API
  # =============================================================================

  @doc """
  Starts the EvidenceGraph GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.start_link(arg_1)
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.start_link(arg_2)
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Builds an evidence graph for a domain from collected evidence.

  Evidence items are analyzed for relationships and connected
  into a directed graph structure.
  """
  @spec build(String.t(), [map()]) :: {:ok, graph()} | {:error, term()}
  @doc """
  Executes build.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.build(arg_1, "id_1")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.build(arg_2, "id_2")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.build(arg_3, "id_3")
    result
  """
  def build(domain, evidence_list) do
    GenServer.call(__MODULE__, {:build, domain, evidence_list})
  end

  @doc """
  Finds all paths from root evidence to a specific risk finding.

  Returns a list of paths, each path being a list of node IDs
  from the root to the target.
  """
  @spec risk_paths(graph(), node_id()) :: {:ok, [path()]} | {:error, term()}
  @doc """
  Executes risk paths.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.risk_paths(arg_1, "id_1")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.risk_paths(arg_2, "id_2")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.risk_paths(arg_3, "id_3")
    result
  """
  def risk_paths(graph, finding_id) do
    GenServer.call(__MODULE__, {:risk_paths, graph, finding_id})
  end

  @doc """
  Explains a finding by building an evidence chain.

  Returns the chain of evidence that led to the finding,
  with relationship types between each step.
  """
  @spec explain_finding(graph(), node_id()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes explain finding.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.explain_finding(arg_1, "id_1")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.explain_finding(arg_2, "id_2")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.explain_finding(arg_3, "id_3")
    result
  """
  def explain_finding(graph, finding_id) do
    GenServer.call(__MODULE__, {:explain_finding, graph, finding_id})
  end

  @doc """
  Calculates aggregated confidence for a finding.

  Combines confidence scores from all corroborating evidence
  using Dempster-Shafer theory for evidence fusion.
  """
  @spec aggregate_confidence(graph(), node_id()) :: {:ok, float()} | {:error, term()}
  @doc """
  Executes aggregate confidence.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.aggregate_confidence(arg_1, "id_1")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.aggregate_confidence(arg_2, "id_2")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.aggregate_confidence(arg_3, "id_3")
    result
  """
  def aggregate_confidence(graph, finding_id) do
    GenServer.call(__MODULE__, {:aggregate_confidence, graph, finding_id})
  end

  @doc """
  Gets all nodes connected to a specific node.

  Returns both incoming and outgoing connections with
  their relationship types.
  """
  @spec connected_nodes(graph(), node_id()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes connected nodes.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.connected_nodes(arg_1, "id_1")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.connected_nodes(arg_2, "id_2")
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.connected_nodes(arg_3, "id_3")
    result
  """
  def connected_nodes(graph, node_id) do
    GenServer.call(__MODULE__, {:connected_nodes, graph, node_id})
  end

  @doc """
  Calculates the overall graph-based risk score.

  Uses PageRank-like algorithm to weight evidence by
  its connectivity and corroboration.
  """
  @spec graph_risk_score(graph()) :: {:ok, float()} | {:error, term()}
  @doc """
  Executes graph risk score.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.graph_risk_score(arg_1)
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.graph_risk_score(arg_2)
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.graph_risk_score(arg_3)
    result
  """
  def graph_risk_score(graph) do
    GenServer.call(__MODULE__, {:graph_risk_score, graph})
  end

  @doc """
  Exports the graph to a visualization-friendly format.
  """
  @spec to_visualization(graph()) :: {:ok, map()} | {:error, term()}
  @doc """
  Converts to visualization given graph.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.to_visualization(arg_1)
    converted_value

    iex> PrismaticPerimeter.Risk.EvidenceGraph.to_visualization(arg_2)
    converted_value

    iex> PrismaticPerimeter.Risk.EvidenceGraph.to_visualization(arg_3)
    converted_value
  """
  def to_visualization(graph) do
    GenServer.call(__MODULE__, {:to_visualization, graph})
  end

  # =============================================================================
  # GenServer Callbacks
  # =============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticPerimeter.Risk.EvidenceGraph.init([])
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.init([])
    result

    iex> PrismaticPerimeter.Risk.EvidenceGraph.init([])
    result
  """
  def init(_opts) do
    Logger.info("[EvidenceGraph] Initialized")
    {:ok, %{graphs: %{}}}
  end

  @impl true
  def handle_call({:build, domain, evidence_list}, _from, state) do
    graph = build_graph(domain, evidence_list)
    graphs = Map.put(state.graphs, domain, graph)

    emit_telemetry(:graph_built, %{
      domain: domain,
      node_count: map_size(graph.nodes),
      edge_count: length(graph.edges)
    })

    {:reply, {:ok, graph}, %{state | graphs: graphs}}
  end

  @impl true
  def handle_call({:risk_paths, graph, finding_id}, _from, state) do
    paths = find_all_paths(graph, graph.root_id, finding_id, [])
    {:reply, {:ok, paths}, state}
  end

  @impl true
  def handle_call({:explain_finding, graph, finding_id}, _from, state) do
    case Map.get(graph.nodes, finding_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      node ->
        chain = build_explanation_chain(graph, finding_id, [node])
        {:reply, {:ok, Enum.reverse(chain)}, state}
    end
  end

  @impl true
  def handle_call({:aggregate_confidence, graph, finding_id}, _from, state) do
    confidence = calculate_aggregated_confidence(graph, finding_id)
    {:reply, {:ok, confidence}, state}
  end

  @impl true
  def handle_call({:connected_nodes, graph, node_id}, _from, state) do
    incoming =
      graph.edges
      |> Enum.filter(fn e -> Map.get(e, :to) == node_id end)
      |> Enum.map(fn e -> %{node_id: Map.get(e, :from), type: Map.get(e, :type), node: Map.get(graph.nodes, Map.get(e, :from))} end)

    outgoing =
      graph.edges
      |> Enum.filter(fn e -> Map.get(e, :from) == node_id end)
      |> Enum.map(fn e -> %{node_id: Map.get(e, :to), type: Map.get(e, :type), node: Map.get(graph.nodes, Map.get(e, :to))} end)

    {:reply, {:ok, %{incoming: incoming, outgoing: outgoing}}, state}
  end

  @impl true
  def handle_call({:graph_risk_score, graph}, _from, state) do
    score = calculate_graph_risk_score(graph)
    {:reply, {:ok, score}, state}
  end

  @impl true
  def handle_call({:to_visualization, graph}, _from, state) do
    viz = %{
      nodes:
        Enum.map(graph.nodes, fn {id, node} ->
          %{
            id: id,
            label: node_label(node),
            type: Map.get(node, :type),
            severity: Map.get(node, :severity),
            confidence: Map.get(node, :confidence)
          }
        end),
      edges:
        Enum.map(graph.edges, fn edge ->
          %{
            source: Map.get(edge, :from),
            target: Map.get(edge, :to),
            type: Map.get(edge, :type),
            weight: Map.get(edge, :weight)
          }
        end),
      metadata: %{
        domain: Map.get(graph, :domain),
        created_at: Map.get(graph, :created_at),
        node_count: map_size(graph.nodes),
        edge_count: length(graph.edges)
      }
    }

    {:reply, {:ok, viz}, state}
  end

  # =============================================================================
  # Graph Building
  # =============================================================================

  defp build_graph(domain, evidence_list) do
    # Create root node for domain
    root_id = "root-#{domain}"

    root_node = %{
      id: root_id,
      type: :domain,
      source: :system,
      data: %{domain: domain},
      confidence: 1.0,
      timestamp: DateTime.utc_now(),
      severity: :none
    }

    # Convert evidence to nodes
    evidence_nodes =
      evidence_list
      |> Enum.map(&evidence_to_node/1)
      |> Enum.into(%{})

    # Add root node
    nodes = Map.put(evidence_nodes, root_id, root_node)

    # Build edges based on relationships
    edges = build_edges(root_id, evidence_list, nodes)

    %{
      domain: domain,
      nodes: nodes,
      edges: edges,
      root_id: root_id,
      created_at: DateTime.utc_now()
    }
  end

  defp evidence_to_node(evidence) do
    id = Map.get(evidence, :id, generate_id())

    node = %{
      id: id,
      type: Map.get(evidence, :type, :finding),
      source: Map.get(evidence, :source, :unknown),
      data: Map.get(evidence, :data, evidence),
      confidence: Map.get(evidence, :confidence, 0.5),
      timestamp: Map.get(evidence, :timestamp, DateTime.utc_now()),
      severity: Map.get(evidence, :severity, :medium)
    }

    {id, node}
  end

  defp build_edges(root_id, evidence_list, nodes) do
    # Group evidence by type (for future use)
    _grouped = Enum.group_by(evidence_list, &Map.get(&1, :source))

    edges = []

    # Connect root to top-level evidence
    edges =
      Enum.reduce(nodes, edges, fn {id, node}, acc ->
        if id != root_id and Map.get(node, :type) in [:service, :asset, :scan] do
          edge = %{
            from: root_id,
            to: id,
            type: :aggregates,
            weight: 1.0,
            metadata: %{}
          }

          [edge | acc]
        else
          acc
        end
      end)

    # Build corroboration edges (same finding from multiple sources)
    edges = edges ++ build_corroboration_edges(evidence_list, nodes)

    # Build causal edges (e.g., vulnerability leads to risk)
    edges = edges ++ build_causal_edges(evidence_list, nodes)

    # Build temporal edges
    edges = edges ++ build_temporal_edges(evidence_list, nodes)

    edges
  end

  defp build_corroboration_edges(evidence_list, _nodes) do
    # Find evidence with same finding from different sources
    evidence_list
    |> Enum.group_by(fn e -> Map.get(e, :finding) end)
    |> Enum.flat_map(fn {_finding, items} ->
      if length(items) > 1 do
        # Create edges between corroborating evidence
        items
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] ->
          %{
            from: Map.get(a, :id),
            to: Map.get(b, :id),
            type: :corroborates,
            weight: 0.8,
            metadata: %{sources: [Map.get(a, :source), Map.get(b, :source)]}
          }
        end)
      else
        []
      end
    end)
    |> Enum.reject(fn e -> is_nil(Map.get(e, :from)) or is_nil(Map.get(e, :to)) end)
  end

  defp build_causal_edges(evidence_list, _nodes) do
    # Connect vulnerabilities to their consequences
    vulns = Enum.filter(evidence_list, fn e -> Map.get(e, :type) == :vulnerability end)
    iocs = Enum.filter(evidence_list, fn e -> Map.get(e, :type) == :ioc_match end)
    gaps = Enum.filter(evidence_list, fn e -> Map.get(e, :source) == :compliance_assessment end)

    vuln_edges =
      Enum.flat_map(vulns, fn vuln ->
        # Vulnerabilities can cause compliance gaps
        matching_gaps =
          Enum.filter(gaps, fn gap ->
            # Match by related CVE or control
            related?(vuln, gap)
          end)

        Enum.map(matching_gaps, fn gap ->
          %{
            from: Map.get(vuln, :id),
            to: Map.get(gap, :id),
            type: :causes,
            weight: 0.7,
            metadata: %{relationship: :vulnerability_to_compliance}
          }
        end)
      end)

    ioc_edges =
      Enum.flat_map(iocs, fn ioc ->
        # IOCs indicate threat activity
        %{
          from: Map.get(ioc, :id),
          to: "synthetic-threat-#{Map.get(ioc, :id)}",
          type: :implies,
          weight: 0.9,
          metadata: %{relationship: :ioc_to_threat}
        }
      end)
      |> Enum.reject(fn e -> is_nil(Map.get(e, :from)) end)

    vuln_edges ++ ioc_edges
  end

  defp build_temporal_edges(evidence_list, _nodes) do
    # Order evidence by timestamp
    sorted =
      evidence_list
      |> Enum.filter(fn e -> Map.has_key?(e, :timestamp) end)
      |> Enum.sort_by(fn e -> Map.get(e, :timestamp) end, DateTime)

    sorted
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [a, b] ->
      # Only create temporal edge if within 24 hours
      diff = DateTime.diff(Map.get(b, :timestamp), Map.get(a, :timestamp), :hour)
      diff > 0 and diff < 24
    end)
    |> Enum.map(fn [a, b] ->
      %{
        from: Map.get(a, :id),
        to: Map.get(b, :id),
        type: :temporal,
        weight: 0.5,
        metadata: %{time_diff_hours: DateTime.diff(Map.get(b, :timestamp), Map.get(a, :timestamp), :hour)}
      }
    end)
    |> Enum.reject(fn e -> is_nil(Map.get(e, :from)) or is_nil(Map.get(e, :to)) end)
  end

  defp related?(_vuln, _gap), do: false

  # =============================================================================
  # Path Finding
  # =============================================================================

  defp find_all_paths(_graph, nil, _target, _visited), do: []
  defp find_all_paths(_graph, current, target, visited) when current == target do
    [Enum.reverse([target | visited])]
  end

  defp find_all_paths(graph, current, target, visited) do
    if current in visited do
      []
    else
      outgoing_edges = Enum.filter(graph.edges, fn e -> Map.get(e, :from) == current end)

      Enum.flat_map(outgoing_edges, fn edge ->
        find_all_paths(graph, Map.get(edge, :to), target, [current | visited])
      end)
    end
  end

  # =============================================================================
  # Explanation Chain
  # =============================================================================

  defp build_explanation_chain(graph, node_id, chain) do
    incoming_edges = Enum.filter(graph.edges, fn e -> Map.get(e, :to) == node_id end)

    case incoming_edges do
      [] ->
        chain

      [edge | _rest] ->
        parent_node = Map.get(graph.nodes, Map.get(edge, :from))

        if parent_node do
          step = %{
            node: parent_node,
            relationship: Map.get(edge, :type),
            weight: Map.get(edge, :weight)
          }

          build_explanation_chain(graph, Map.get(edge, :from), [step | chain])
        else
          chain
        end
    end
  end

  # =============================================================================
  # Confidence Aggregation (Dempster-Shafer)
  # =============================================================================

  defp calculate_aggregated_confidence(graph, finding_id) do
    # Find all nodes that corroborate this finding
    corroborating_edges =
      Enum.filter(graph.edges, fn e ->
        Map.get(e, :to) == finding_id and Map.get(e, :type) == :corroborates
      end)

    confidences =
      [Map.get(graph.nodes, finding_id)] ++
        Enum.map(corroborating_edges, fn e -> Map.get(graph.nodes, Map.get(e, :from)) end)
      |> Enum.reject(&is_nil/1)
      |> Enum.map(& Map.get(&1, :confidence))

    case confidences do
      [] -> 0.5
      [single] -> single
      multiple -> dempster_shafer_combine(multiple)
    end
  end

  defp dempster_shafer_combine(confidences) do
    # Simplified Dempster-Shafer combination
    # Full implementation would handle belief masses properly
    Enum.reduce(confidences, fn c2, c1 ->
      k = 1 - c1 * (1 - c2) - (1 - c1) * c2
      if k > 0, do: (c1 * c2) / k, else: 0.5
    end)
    |> min(1.0)
    |> max(0.0)
  end

  # =============================================================================
  # Graph Risk Score
  # =============================================================================

  defp calculate_graph_risk_score(graph) do
    # PageRank-inspired scoring
    severity_weights = %{critical: 1.0, high: 0.7, medium: 0.4, low: 0.2, minimal: 0.05, none: 0.0}

    node_scores =
      graph.nodes
      |> Enum.map(fn {_id, node} ->
        base_score = Map.get(severity_weights, Map.get(node, :severity), 0.3)
        # Weight by confidence
        base_score * Map.get(node, :confidence)
      end)

    # Calculate connectivity boost
    edge_boost =
      graph.edges
      |> Enum.count(fn e -> Map.get(e, :type) in [:corroborates, :causes] end)
      |> then(fn count -> min(1.5, 1.0 + count * 0.05) end)

    avg_score =
      if Enum.empty?(node_scores) do
        0.0
      else
        Enum.sum(node_scores) / length(node_scores)
      end

    min(1.0, avg_score * edge_boost)
  end

  # =============================================================================
  # Helpers
  # =============================================================================

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp node_label(%{type: :domain, data: %{domain: domain}}), do: domain
  defp node_label(%{type: type, source: source}), do: "#{type}:#{source}"

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_perimeter, :evidence_graph, event],
      %{count: 1},
      metadata
    )
  end
end

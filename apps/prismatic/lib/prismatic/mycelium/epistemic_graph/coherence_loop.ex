defmodule Prismatic.Mycelium.EpistemicGraph.CoherenceLoop do
  @moduledoc """
  Coherence Audit Loop - Continuous monitoring and repair of epistemic consistency.

  This module implements a self-monitoring system that continuously evaluates the
  epistemic graph for logical inconsistencies, contradictions, and coherence violations.
  When violations are detected, it generates repair tickets for the Society system
  to resolve through emergent governance.

  ## Core Responsibilities

  1. **Contradiction Detection**: Identifies nodes with conflicting high-confidence beliefs
  2. **Consistency Monitoring**: Validates logical relationships between connected nodes
  3. **Coherence Scoring**: Quantifies overall epistemic health of graph regions
  4. **Repair Ticket Generation**: Creates actionable repair requests for Society system
  5. **Continuous Auditing**: Runs periodic coherence checks every 30 seconds

  ## Coherence Metrics

  - **Local Coherence**: Consistency within node neighborhoods
  - **Global Coherence**: Overall graph consistency score
  - **Violation Severity**: Classification of coherence problems
  - **Repair Urgency**: Priority scoring for repair tickets

  ## Integration with Society System

  The coherence loop acts as a bridge between the epistemic graph and society governance:

      EpistemicGraph --[violations]--> CoherenceLoop --[repair_tickets]--> Society

  ## Usage

      # Start coherence monitoring
      {:ok, pid} = CoherenceLoop.start_link()

      # Manual coherence check
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Get coherence health metrics
      {:ok, health} = CoherenceLoop.get_health_metrics()
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.EpistemicGraph.{Node, MemoryStore}

  @type violation_type ::
          :contradiction | :inconsistency | :missing_evidence | :circular_reasoning
  @type severity :: :critical | :high | :medium | :low
  # 0.0 (incoherent) to 1.0 (perfectly coherent)
  @type coherence_score :: float()

  @type coherence_violation :: %{
          id: binary(),
          type: violation_type(),
          severity: severity(),
          nodes_involved: [binary()],
          confidence_threshold: float(),
          description: binary(),
          detected_at: DateTime.t(),
          evidence: [map()],
          suggested_resolution: binary()
        }

  @type coherence_metrics :: %{
          global_coherence_score: coherence_score(),
          local_coherence_scores: %{binary() => coherence_score()},
          active_violations: [coherence_violation()],
          total_violations_detected: non_neg_integer(),
          violations_resolved: non_neg_integer(),
          average_resolution_time_hours: float(),
          last_audit_timestamp: DateTime.t()
        }

  # Coherence check interval (30 seconds)
  @coherence_check_interval_ms 30_000

  # Confidence thresholds for violation detection
  @high_confidence_threshold 0.8
  @contradiction_threshold 0.7
  @consistency_threshold 0.6

  defstruct [
    :running,
    :last_check,
    :metrics,
    :active_violations,
    :violation_history
  ]

  ## Public API

  @doc """
  Starts the coherence monitoring loop.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs immediate coherence check of the entire epistemic graph.
  """
  @spec check_coherence() :: {:ok, [coherence_violation()]} | {:error, term()}
  def check_coherence do
    GenServer.call(__MODULE__, :check_coherence, 30_000)
  end

  @doc """
  Gets current coherence health metrics.
  """
  @spec get_health_metrics() :: {:ok, coherence_metrics()} | {:error, term()}
  def get_health_metrics do
    GenServer.call(__MODULE__, :get_health_metrics, 30_000)
  end

  @doc """
  Gets active coherence violations.
  """
  @spec get_active_violations() :: {:ok, [coherence_violation()]} | {:error, term()}
  def get_active_violations do
    GenServer.call(__MODULE__, :get_active_violations, 30_000)
  end

  @doc """
  Manually reports a violation as resolved.
  """
  @spec mark_violation_resolved(binary(), binary()) :: :ok | {:error, term()}
  def mark_violation_resolved(violation_id, resolution_notes) do
    GenServer.cast(__MODULE__, {:mark_resolved, violation_id, resolution_notes})
  end

  @doc """
  Calculates coherence score for a specific node and its neighborhood.
  """
  @spec calculate_local_coherence(binary()) :: {:ok, coherence_score()} | {:error, term()}
  def calculate_local_coherence(node_id) do
    GenServer.call(__MODULE__, {:calculate_local_coherence, node_id}, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Schedule first coherence check
    schedule_coherence_check()

    state = %__MODULE__{
      running: false,
      last_check: nil,
      metrics: initialize_metrics(),
      active_violations: [],
      violation_history: []
    }

    Logger.info("[CoherenceLoop] Started with #{@coherence_check_interval_ms}ms check interval")

    {:ok, state}
  end

  @impl true
  def handle_call(:check_coherence, _from, %{running: true} = state) do
    {:reply, {:error, :coherence_check_already_running}, state}
  end

  @impl true
  def handle_call(:check_coherence, _from, state) do
    case perform_coherence_audit(state) do
      {:ok, violations, updated_state} ->
        {:reply, {:ok, violations}, updated_state}

      {:error, reason} ->
        Logger.error("[CoherenceLoop] Coherence check failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_health_metrics, _from, state) do
    {:reply, {:ok, state.metrics}, state}
  end

  @impl true
  def handle_call(:get_active_violations, _from, state) do
    {:reply, {:ok, state.active_violations}, state}
  end

  @impl true
  def handle_call({:calculate_local_coherence, node_id}, _from, state) do
    case calculate_node_coherence(node_id) do
      {:ok, score} -> {:reply, {:ok, score}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_cast({:mark_resolved, violation_id, resolution_notes}, state) do
    case find_and_remove_violation(state.active_violations, violation_id) do
      {nil, _remaining} ->
        Logger.warning("[CoherenceLoop] Violation #{violation_id} not found in active violations")
        {:noreply, state}

      {resolved_violation, remaining_violations} ->
        resolved_at = DateTime.utc_now() |> DateTime.truncate(:second)

        resolution_time =
          DateTime.diff(resolved_at, resolved_violation.detected_at, :millisecond) / 3600.0

        resolved_record =
          Map.merge(resolved_violation, %{
            resolved_at: resolved_at,
            resolution_notes: resolution_notes,
            resolution_time_hours: resolution_time
          })

        updated_metrics = update_resolution_metrics(state.metrics, resolution_time)
        updated_history = [resolved_record | state.violation_history]

        Logger.info(
          "[CoherenceLoop] Violation #{violation_id} resolved in #{Float.round(resolution_time, 2)}h"
        )

        new_state = %{
          state
          | active_violations: remaining_violations,
            metrics: updated_metrics,
            violation_history: updated_history
        }

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:coherence_check, state) do
    # Schedule next check
    schedule_coherence_check()

    # Perform coherence audit asynchronously
    Task.start(fn ->
      case check_coherence() do
        {:ok, violations} ->
          if violations != [] do
            Logger.debug("[CoherenceLoop] Found #{length(violations)} coherence violations")
          end

        {:error, :coherence_check_already_running} ->
          Logger.debug("[CoherenceLoop] Skipping check - already running")

        {:error, reason} ->
          Logger.warning("[CoherenceLoop] Check failed: #{inspect(reason)}")
      end
    end)

    {:noreply, state}
  end

  ## Private Functions

  defp schedule_coherence_check do
    Process.send_after(self(), :coherence_check, @coherence_check_interval_ms)
  end

  defp perform_coherence_audit(state) do
    start_time = System.monotonic_time(:millisecond)
    new_state = %{state | running: true}

    try do
      # Get all nodes and edges from the graph
      with {:ok, nodes} <- MemoryStore.list_nodes(),
           {:ok, edges} <- get_all_edges_from_nodes(nodes) do
        # Detect various types of violations
        violations =
          [
            detect_contradictions(nodes, edges),
            detect_inconsistencies(nodes, edges),
            detect_missing_evidence(nodes, edges),
            detect_circular_reasoning(nodes, edges)
          ]
          |> List.flatten()
          |> Enum.sort_by(& &1.severity, &severity_order/2)

        # Generate repair tickets for new violations
        new_violations = filter_new_violations(violations, state.active_violations)

        if new_violations != [] do
          generate_repair_tickets(new_violations)
          Logger.info("[CoherenceLoop] Generated #{length(new_violations)} repair tickets")
        end

        # Update metrics
        duration_ms = System.monotonic_time(:millisecond) - start_time
        global_coherence = calculate_global_coherence(nodes, violations)
        local_coherence = calculate_all_local_coherence(nodes, edges)

        updated_metrics = %{
          new_state.metrics
          | global_coherence_score: global_coherence,
            local_coherence_scores: local_coherence,
            active_violations: violations,
            total_violations_detected:
              new_state.metrics.total_violations_detected + length(new_violations),
            last_audit_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        final_state = %{
          new_state
          | running: false,
            last_check: DateTime.utc_now() |> DateTime.truncate(:second),
            metrics: updated_metrics,
            active_violations: violations
        }

        Logger.debug(
          "[CoherenceLoop] Coherence audit complete in #{duration_ms}ms, global score: #{Float.round(global_coherence, 3)}"
        )

        {:ok, violations, final_state}
      else
        error ->
          Logger.error("[CoherenceLoop] Failed to get graph data: #{inspect(error)}")
          {:error, error}
      end
    catch
      kind, reason ->
        Logger.error("[CoherenceLoop] Audit failed: #{kind} #{inspect(reason)}")
        {:error, {kind, reason}}
    after
      # Always reset running state
      %{new_state | running: false}
    end
  end

  # Detect contradictory beliefs with high confidence
  defp detect_contradictions(nodes, edges) do
    nodes
    |> Enum.filter(&(&1.confidence > @contradiction_threshold))
    |> Enum.group_by(&extract_claim_key(&1))
    |> Enum.flat_map(fn {_claim_key, group_nodes} ->
      find_contradictory_pairs(group_nodes, edges)
    end)
  end

  # Detect logical inconsistencies in connected nodes
  defp detect_inconsistencies(nodes, edges) do
    edges
    |> Enum.filter(&(&1.relation_type in [:supports, :contradicts, :derives]))
    |> Enum.flat_map(fn edge ->
      check_edge_consistency(edge, nodes)
    end)
  end

  # Detect beliefs lacking sufficient evidence
  defp detect_missing_evidence(nodes, edges) do
    nodes
    |> Enum.filter(&(&1.type == :belief and &1.confidence > @high_confidence_threshold))
    |> Enum.flat_map(fn belief_node ->
      check_evidence_sufficiency(belief_node, edges, nodes)
    end)
  end

  # Detect circular reasoning patterns
  defp detect_circular_reasoning(nodes, edges) do
    # Build adjacency graph and detect cycles
    graph = build_reasoning_graph(edges)

    nodes
    |> Enum.flat_map(fn node ->
      detect_cycles_from_node(node.id, graph)
    end)
  end

  defp extract_claim_key(%Node{content: content}) do
    # Extract a normalized key from the node content for contradiction detection
    case content do
      %{claim: claim} when is_binary(claim) ->
        String.downcase(String.trim(claim))

      %{statement: statement} when is_binary(statement) ->
        String.downcase(String.trim(statement))

      _ ->
        inspect(content)
    end
  end

  defp find_contradictory_pairs([], _edges), do: []
  defp find_contradictory_pairs([_single], _edges), do: []

  defp find_contradictory_pairs(nodes, edges) do
    for n1 <- nodes,
        n2 <- nodes,
        # Avoid duplicate pairs
        n1.id < n2.id,
        are_contradictory?(n1, n2, edges) do
      create_violation(
        :contradiction,
        :high,
        [n1.id, n2.id],
        "High confidence contradiction between beliefs",
        %{node1: n1, node2: n2}
      )
    end
  end

  defp are_contradictory?(n1, n2, edges) do
    # Check if nodes have contradictory relations or opposite claims
    contradictory_edge? =
      Enum.any?(edges, fn edge ->
        (edge.from_node_id == n1.id and edge.to_node_id == n2.id and
           edge.relation_type == :contradicts) or
          (edge.from_node_id == n2.id and edge.to_node_id == n1.id and
             edge.relation_type == :contradicts)
      end)

    contradictory_edge? or semantic_contradiction?(n1, n2)
  end

  defp semantic_contradiction?(%Node{content: c1}, %Node{content: c2}) do
    # Simple semantic contradiction detection
    # This could be enhanced with more sophisticated NLP
    case {c1, c2} do
      {%{claim: claim1}, %{claim: claim2}} ->
        contains_negation?(claim1, claim2) or contains_negation?(claim2, claim1)

      _ ->
        false
    end
  end

  defp contains_negation?(claim1, claim2) do
    # Basic negation detection - could be enhanced
    negations = ["not", "no", "never", "isn't", "aren't", "doesn't", "don't", "won't", "can't"]

    claim1_words = String.split(String.downcase(claim1))
    claim2_words = String.split(String.downcase(claim2))

    # Check if one contains negation and they share key terms
    negation_in_1 = Enum.any?(claim1_words, &(&1 in negations))
    negation_in_2 = Enum.any?(claim2_words, &(&1 in negations))

    negation_in_1 != negation_in_2 and has_shared_terms?(claim1_words, claim2_words)
  end

  defp has_shared_terms?(words1, words2) do
    # Filter out common stop words and check for shared meaningful terms
    stop_words = [
      "the",
      "is",
      "a",
      "an",
      "and",
      "or",
      "but",
      "in",
      "on",
      "at",
      "to",
      "for",
      "of",
      "with"
    ]

    meaningful1 = words1 -- stop_words
    meaningful2 = words2 -- stop_words

    length(meaningful1 -- (meaningful1 -- meaningful2)) >= 2
  end

  defp check_edge_consistency(edge, nodes) do
    case {find_node(nodes, edge.from_node_id), find_node(nodes, edge.to_node_id)} do
      {%Node{} = from_node, %Node{} = to_node} ->
        check_relation_consistency(edge, from_node, to_node)

      _ ->
        []
    end
  end

  defp check_relation_consistency(edge, from_node, to_node) do
    case edge.relation_type do
      :supports ->
        if from_node.confidence > @consistency_threshold and to_node.confidence < 0.3 do
          [
            create_violation(
              :inconsistency,
              :medium,
              [from_node.id, to_node.id],
              "High confidence support for low confidence belief",
              %{support_confidence: from_node.confidence, belief_confidence: to_node.confidence}
            )
          ]
        else
          []
        end

      :contradicts ->
        if from_node.confidence > @consistency_threshold and
             to_node.confidence > @consistency_threshold do
          [
            create_violation(
              :inconsistency,
              :high,
              [from_node.id, to_node.id],
              "Both contradictory beliefs have high confidence",
              %{from_confidence: from_node.confidence, to_confidence: to_node.confidence}
            )
          ]
        else
          []
        end

      _ ->
        []
    end
  end

  defp check_evidence_sufficiency(belief_node, edges, nodes) do
    supporting_edges =
      Enum.filter(edges, fn edge ->
        edge.to_node_id == belief_node.id and edge.relation_type == :supports
      end)

    support_count = Enum.count(supporting_edges)

    if support_count < 2 do
      [
        create_violation(
          :missing_evidence,
          :medium,
          [belief_node.id],
          "High confidence belief lacks sufficient supporting evidence",
          %{confidence: belief_node.confidence, support_count: support_count}
        )
      ]
    else
      # Check quality of supporting evidence
      supporting_nodes =
        Enum.map(supporting_edges, fn edge ->
          find_node(nodes, edge.from_node_id)
        end)
        |> Enum.reject(&is_nil/1)

      avg_support_confidence =
        supporting_nodes
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(supporting_nodes))

      if avg_support_confidence < 0.5 do
        [
          create_violation(
            :missing_evidence,
            :low,
            [belief_node.id],
            "High confidence belief supported by low confidence evidence",
            %{
              belief_confidence: belief_node.confidence,
              avg_support_confidence: avg_support_confidence
            }
          )
        ]
      else
        []
      end
    end
  end

  defp build_reasoning_graph(edges) do
    edges
    |> Enum.filter(&(&1.relation_type in [:derives, :supports]))
    |> Enum.group_by(& &1.from_node_id, & &1.to_node_id)
  end

  defp detect_cycles_from_node(node_id, graph) do
    case detect_cycle(node_id, graph, MapSet.new([node_id]), [node_id]) do
      {:cycle, path} ->
        [
          create_violation(
            :circular_reasoning,
            :high,
            path,
            "Circular reasoning detected in belief chain",
            %{cycle_path: path, cycle_length: length(path)}
          )
        ]

      :no_cycle ->
        []
    end
  end

  defp detect_cycle(_current, _graph, _visited, _path, depth \\ 0)
  defp detect_cycle(_current, _graph, _visited, _path, depth) when depth > 10, do: :no_cycle

  defp detect_cycle(current, graph, visited, path, depth) do
    neighbors = Map.get(graph, current, [])

    Enum.reduce_while(neighbors, :no_cycle, fn neighbor, _acc ->
      cond do
        neighbor in visited ->
          {:halt, {:cycle, path ++ [neighbor]}}

        true ->
          new_visited = MapSet.put(visited, neighbor)
          new_path = path ++ [neighbor]

          case detect_cycle(neighbor, graph, new_visited, new_path, depth + 1) do
            {:cycle, cycle_path} -> {:halt, {:cycle, cycle_path}}
            :no_cycle -> {:cont, :no_cycle}
          end
      end
    end)
  end

  defp create_violation(type, severity, nodes_involved, description, evidence) do
    %{
      id: Ecto.UUID.generate(),
      type: type,
      severity: severity,
      nodes_involved: nodes_involved,
      confidence_threshold: @high_confidence_threshold,
      description: description,
      detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
      evidence: evidence,
      suggested_resolution: suggest_resolution(type, evidence)
    }
  end

  defp suggest_resolution(:contradiction, _evidence) do
    "Review contradictory beliefs and gather additional evidence to resolve conflict"
  end

  defp suggest_resolution(:inconsistency, _evidence) do
    "Adjust confidence levels or review supporting relationships"
  end

  defp suggest_resolution(:missing_evidence, _evidence) do
    "Gather additional supporting evidence or reduce confidence level"
  end

  defp suggest_resolution(:circular_reasoning, _evidence) do
    "Break circular reasoning chain by identifying independent evidence"
  end

  defp find_node(nodes, node_id) do
    Enum.find(nodes, &(&1.id == node_id))
  end

  defp filter_new_violations(violations, active_violations) do
    active_ids = MapSet.new(active_violations, & &1.id)
    Enum.reject(violations, &MapSet.member?(active_ids, &1.id))
  end

  defp generate_repair_tickets(violations) do
    Enum.each(violations, fn violation ->
      repair_ticket = %{
        id: Ecto.UUID.generate(),
        violation_id: violation.id,
        type: :coherence_violation,
        priority: severity_to_priority(violation.severity),
        description: violation.description,
        nodes_involved: violation.nodes_involved,
        evidence: violation.evidence,
        suggested_actions: [violation.suggested_resolution],
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        status: :pending
      }

      # Submit repair ticket to Society RepairQueue
      case Prismatic.Societies.RepairQueue.submit_repair_ticket(repair_ticket) do
        {:ok, ticket_id} ->
          Logger.info(
            "[CoherenceLoop] Repair ticket #{ticket_id} submitted to Society for #{violation.type} violation"
          )

        {:error, reason} ->
          Logger.warning(
            "[CoherenceLoop] Failed to submit repair ticket for #{violation.type} violation: #{inspect(reason)}"
          )
      end
    end)
  end

  defp severity_to_priority(:critical), do: :critical
  defp severity_to_priority(:high), do: :high
  defp severity_to_priority(:medium), do: :normal
  defp severity_to_priority(:low), do: :low

  defp severity_order(:critical, _), do: true
  defp severity_order(:high, :critical), do: false
  defp severity_order(:high, _), do: true
  defp severity_order(:medium, s) when s in [:critical, :high], do: false
  defp severity_order(:medium, _), do: true
  defp severity_order(:low, _), do: false

  defp calculate_global_coherence(nodes, violations) do
    if Enum.empty?(nodes) do
      1.0
    else
      violation_count = Enum.count(violations)
      node_count = Enum.count(nodes)
      violation_penalty = violation_count / node_count
      max(0.0, 1.0 - violation_penalty)
    end
  end

  defp calculate_all_local_coherence(nodes, edges) do
    nodes
    |> Enum.map(fn node ->
      {node.id, calculate_node_coherence_internal(node, nodes, edges)}
    end)
    |> Enum.into(%{})
  end

  defp calculate_node_coherence(node_id) do
    with {:ok, nodes} <- MemoryStore.list_nodes(),
         {:ok, edges} <- get_all_edges_from_nodes(nodes),
         %Node{} = node <- find_node(nodes, node_id) do
      score = calculate_node_coherence_internal(node, nodes, edges)
      {:ok, score}
    else
      nil -> {:error, :node_not_found}
      error -> error
    end
  end

  defp calculate_node_coherence_internal(node, nodes, edges) do
    # Get connected nodes
    connected_edges =
      Enum.filter(edges, fn edge ->
        edge.from_node_id == node.id or edge.to_node_id == node.id
      end)

    if Enum.empty?(connected_edges) do
      # Isolated nodes are coherent by default
      1.0
    else
      # Calculate consistency with connected nodes
      consistency_scores =
        Enum.map(connected_edges, fn edge ->
          other_node_id =
            if edge.from_node_id == node.id,
              do: edge.to_node_id,
              else: edge.from_node_id

          case find_node(nodes, other_node_id) do
            %Node{} = other_node ->
              calculate_edge_coherence(node, other_node, edge)

            _ ->
              # Unknown connection
              0.5
          end
        end)

      score_count = Enum.count(consistency_scores)
      Enum.sum(consistency_scores) / score_count
    end
  end

  defp calculate_edge_coherence(node1, node2, edge) do
    case edge.relation_type do
      :supports ->
        # Supporting relationship should have aligned confidence
        confidence_alignment = 1.0 - abs(node1.confidence - node2.confidence)
        confidence_alignment * edge.confidence

      :contradicts ->
        # Contradictory relationship should have inverse confidence
        confidence_opposition = abs(node1.confidence - (1.0 - node2.confidence))
        (1.0 - confidence_opposition) * edge.confidence

      :derives ->
        # Derivation should have decreasing or equal confidence
        if node1.confidence >= node2.confidence do
          edge.confidence
        else
          # Penalty for reverse derivation
          edge.confidence * 0.5
        end

      _ ->
        # Neutral for other relationships
        0.5
    end
  end

  defp find_and_remove_violation(violations, violation_id) do
    case Enum.split_with(violations, &(&1.id == violation_id)) do
      {[found], remaining} -> {found, remaining}
      {[], remaining} -> {nil, remaining}
    end
  end

  defp update_resolution_metrics(metrics, resolution_time) do
    total_resolved = metrics.violations_resolved + 1
    current_avg = metrics.average_resolution_time_hours

    new_avg = (current_avg * (total_resolved - 1) + resolution_time) / total_resolved

    %{metrics | violations_resolved: total_resolved, average_resolution_time_hours: new_avg}
  end

  defp initialize_metrics do
    %{
      global_coherence_score: 1.0,
      local_coherence_scores: %{},
      active_violations: [],
      total_violations_detected: 0,
      violations_resolved: 0,
      average_resolution_time_hours: 0.0,
      last_audit_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Helper function to get all edges from nodes
  defp get_all_edges_from_nodes(nodes) do
    edges =
      nodes
      |> Enum.flat_map(fn node ->
        case MemoryStore.get_edges(node.id) do
          {:ok, node_edges} -> node_edges
          _ -> []
        end
      end)
      |> Enum.uniq_by(fn edge -> {edge.from_node_id, edge.to_node_id, edge.relation_type} end)

    {:ok, edges}
  end
end

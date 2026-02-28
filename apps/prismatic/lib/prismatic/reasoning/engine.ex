defmodule Prismatic.Reasoning.Engine do
  @moduledoc """
  Core reasoning engine for the epistemic graph.

  Implements multiple reasoning strategies for knowledge inference:
  - **Deductive Reasoning**: Rule-based logical inference (A→B, A true → assert B)
  - **Inductive Reasoning**: Pattern generalization from observations
  - **Abductive Reasoning**: Hypothesis generation to explain observations
  - **Confidence Propagation**: Network-wide confidence updates with temporal decay
  - **Contradiction Detection**: Logical inconsistency identification and resolution
  - **Coherence Analysis**: System-wide consistency metrics

  ## Performance Characteristics

  - **Simple operations**: <50ms (single-node confidence updates)
  - **Complex reasoning**: <100ms (multi-step deductive chains)
  - **Confidence propagation**: <10ms per node
  - **Contradiction detection**: <200ms for graph with 1000 nodes
  - **Coherence calculation**: <300ms for graph with 1000 nodes

  ## Usage

      # Initialize graph and insert nodes
      alias Prismatic.Mycelium.EpistemicGraph.MemoryStore
      alias Prismatic.Reasoning.Engine

      MemoryStore.init()

      {:ok, belief} = MemoryStore.insert_node(:belief, %{claim: "System healthy"}, confidence: 0.7)
      {:ok, obs} = MemoryStore.insert_node(:observation, %{data: "CPU at 15%"}, confidence: 0.95)
      {:ok, _edge} = MemoryStore.link_nodes(obs.id, belief.id, :supports, 0.8)

      # Propagate confidence through network
      {:ok, updates} = Engine.propagate_confidence(belief.id)

      # Detect contradictions
      {:ok, contradictions} = Engine.detect_contradictions()

      # Calculate coherence
      {:ok, report} = Engine.coherence_report()
  """

  alias Prismatic.Mycelium.EpistemicGraph.MemoryStore
  alias Prismatic.Mycelium.EpistemicGraph.Node

  alias Prismatic.Reasoning.{
    ConfidencePropagator,
    ContradictionDetector,
    DeductiveReasoner,
    InductiveReasoner,
    AbductiveReasoner,
    CoherenceCalculator
  }

  require Logger

  @type graph_store :: module()
  @type node_id :: binary()
  @type confidence :: float()
  @type coherence_report :: %{
          coherence_index: float(),
          total_nodes: non_neg_integer(),
          total_edges: non_neg_integer(),
          contradictions: non_neg_integer(),
          support_count: non_neg_integer(),
          contradiction_count: non_neg_integer(),
          derivation_count: non_neg_integer(),
          explanation_count: non_neg_integer(),
          observation_count: non_neg_integer(),
          avg_confidence: float(),
          nodes_by_type: map()
        }

  @doc """
  Infers new knowledge from existing graph through all reasoning strategies.

  Combines deductive, inductive, and abductive reasoning to generate new nodes
  that follow logically from existing knowledge.

  ## Parameters

  - `store` - Graph store module (default: MemoryStore)

  ## Returns

  - `{:ok, [%Node{}]}` - List of newly inferred nodes
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> Engine.infer(MemoryStore)
      {:ok, [%Node{type: :generalization, ...}, %Node{type: :hypothesis, ...}]}
  """
  @spec infer(graph_store()) :: {:ok, [Node.t()]} | {:error, term()}
  def infer(store \\ MemoryStore) do
    with {:ok, deductive} <- DeductiveReasoner.infer(store),
         {:ok, inductive} <- InductiveReasoner.infer(store),
         {:ok, abductive} <- AbductiveReasoner.infer(store) do
      all_inferences = deductive ++ inductive ++ abductive
      Logger.debug("Inferred #{length(all_inferences)} new nodes from reasoning")
      {:ok, all_inferences}
    end
  end

  @doc """
  Performs deductive reasoning from given premises.

  Applies logical rules to derive conclusions from premises. Uses modus ponens,
  modus tollens, and chain reasoning patterns.

  ## Parameters

  - `store` - Graph store module
  - `premise_ids` - List of node IDs to use as premises

  ## Returns

  - `{:ok, [%Node{}]}` - List of conclusion nodes
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> Engine.deduce(MemoryStore, [premise1_id, premise2_id])
      {:ok, [%Node{type: :belief, content: %{claim: "conclusion"}}]}
  """
  @spec deduce(graph_store(), [node_id()]) :: {:ok, [Node.t()]} | {:error, term()}
  def deduce(store \\ MemoryStore, premise_ids) do
    DeductiveReasoner.deduce_from_premises(store, premise_ids)
  end

  @doc """
  Performs inductive reasoning to find patterns and generalizations.

  Clusters similar observations/beliefs and creates generalization nodes
  that abstract common patterns.

  ## Parameters

  - `store` - Graph store module
  - `filter` - Optional filter map (e.g., `%{type: :observation, min_confidence: 0.8}`)

  ## Returns

  - `{:ok, [%Node{}]}` - List of generalization nodes
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> Engine.induce(MemoryStore, %{type: :observation, min_confidence: 0.9})
      {:ok, [%Node{type: :generalization, content: %{pattern: "High CPU correlates with slow response"}}]}
  """
  @spec induce(graph_store(), map()) :: {:ok, [Node.t()]} | {:error, term()}
  def induce(store \\ MemoryStore, filter \\ %{}) do
    InductiveReasoner.induce_patterns(store, filter)
  end

  @doc """
  Performs abductive reasoning to generate explanatory hypotheses.

  Given an observation, generates plausible hypotheses that could explain
  the observation.

  ## Parameters

  - `store` - Graph store module
  - `observation_id` - Node ID of observation to explain

  ## Returns

  - `{:ok, [%Node{}]}` - List of hypothesis nodes
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> {:ok, obs} = MemoryStore.insert_node(:observation, %{data: "Server crash"})
      iex> Engine.abduce(MemoryStore, obs.id)
      {:ok, [%Node{type: :hypothesis, content: %{explanation: "Out of memory"}}, ...]}
  """
  @spec abduce(graph_store(), node_id()) :: {:ok, [Node.t()]} | {:error, term()}
  def abduce(store \\ MemoryStore, observation_id) do
    AbductiveReasoner.generate_hypotheses(store, observation_id)
  end

  @doc """
  Reflects on the entire graph to assess coherence and identify issues.

  Analyzes the graph for:
  - Logical contradictions (cycles, inconsistencies)
  - Confidence distribution
  - Relationship balance
  - Overall coherence index

  ## Parameters

  - `store` - Graph store module (default: MemoryStore)

  ## Returns

  - `{:ok, coherence_report}` - Detailed coherence analysis
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> Engine.reflect(MemoryStore)
      {:ok, %{coherence_index: 0.92, contradictions: 2, avg_confidence: 0.85, ...}}
  """
  @spec reflect(graph_store()) :: {:ok, coherence_report()} | {:error, term()}
  def reflect(store \\ MemoryStore) do
    CoherenceCalculator.calculate(store)
  end

  @doc """
  Propagates confidence updates through the graph starting from a node.

  Uses iterative propagation with sigmoid function and temporal decay:
  - `confidence_new = sigmoid(Σ supports - Σ contradictions)`
  - `c(t) = c0 * exp(-λ * Δt)`
  - Converges when changes < 0.01 between iterations

  ## Parameters

  - `store` - Graph store module
  - `node_id` - Starting node ID
  - `opts` - Options:
    - `:max_iterations` - Maximum propagation iterations (default: 100)
    - `:convergence_threshold` - Stop when changes < threshold (default: 0.01)
    - `:decay_lambda` - Temporal decay factor (default: 0.001)

  ## Returns

  - `{:ok, %{updated_nodes: [node_id], iterations: integer, converged: boolean}}` - Update results
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> Engine.propagate_confidence(MemoryStore, node_id)
      {:ok, %{updated_nodes: [id1, id2, id3], iterations: 5, converged: true}}
  """
  @spec propagate_confidence(graph_store(), node_id(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec propagate_confidence(term()) :: term()
  def propagate_confidence(store \\ MemoryStore, node_id, opts \\ []) do
    ConfidencePropagator.propagate(store, node_id, opts)
  end

  @doc """
  Detects contradictions in the graph.

  Identifies:
  - Contradiction cycles (A contradicts B, B supports A)
  - Mutual contradictions (A contradicts B, B contradicts A)
  - Confidence conflicts (high-confidence contradictory beliefs)

  ## Parameters

  - `store` - Graph store module (default: MemoryStore)

  ## Returns

  - `{:ok, [contradiction_map]}` - List of detected contradictions
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> Engine.detect_contradictions(MemoryStore)
      {:ok, [
        %{type: :cycle, nodes: [id1, id2], severity: :high},
        %{type: :mutual, nodes: [id3, id4], severity: :medium}
      ]}
  """
  @spec detect_contradictions(graph_store()) :: {:ok, [map()]} | {:error, term()}
  def detect_contradictions(store \\ MemoryStore) do
    ContradictionDetector.detect(store)
  end

  @doc """
  Calculates coherence index for the graph.

  Coherence index = 1 - (contradictions / total_relations)

  ## Parameters

  - `store` - Graph store module (default: MemoryStore)

  ## Returns

  - `{:ok, float()}` - Coherence index (0.0 = incoherent, 1.0 = fully coherent)
  - `{:error, term()}` - Error with reason

  ## Examples

      iex> Engine.coherence_index(MemoryStore)
      {:ok, 0.94}
  """
  @spec coherence_index(graph_store()) :: {:ok, float()} | {:error, term()}
  def coherence_index(store \\ MemoryStore) do
    CoherenceCalculator.index(store)
  end

  @doc """
  Returns comprehensive statistics about the reasoning engine performance.

  ## Parameters

  - `store` - Graph store module (default: MemoryStore)

  ## Returns

  - `{:ok, stats_map}` - Performance and usage statistics
  - `{:error, term()}` - Error with reason
  """
  @spec stats(graph_store()) :: {:ok, map()} | {:error, term()}
  def stats(store \\ MemoryStore) do
    with {:ok, graph_stats} <- {:ok, store.stats()},
         {:ok, coherence} <- coherence_index(store),
         {:ok, contradictions} <- detect_contradictions(store) do
      stats = %{
        graph: graph_stats,
        coherence_index: coherence,
        contradiction_count: length(contradictions),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, stats}
    end
  end
end

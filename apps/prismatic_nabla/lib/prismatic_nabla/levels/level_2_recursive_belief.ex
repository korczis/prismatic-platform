defmodule PrismaticNabla.Levels.RecursiveBelief do
  @moduledoc """
  # Level 2 - Recursive Belief Modeling (Theory of Mind)

  Builds beliefs-about-beliefs, enabling second-order structures and
  dependency graphs. This is the foundation of Theory of Mind.

  ## Overview

  Recursive Belief introduces meta-cognition to NABLA. Where Level 1 forms
  beliefs about the world, Level 2 forms beliefs about beliefs. This enables
  Theory of Mind - understanding that other agents have beliefs, and modeling
  what those beliefs might be.

  ## CRITICAL DESIGN PRINCIPLE

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  RECURSION WITH LIMITS.                                         │
  │                                                                 │
  │  "I believe that X believes that I believe that X believes..."  │
  │  must terminate. Max depth: 5 levels.                           │
  │                                                                 │
  │  Confidence decays with each recursion level:                   │
  │  depth_decay = 0.85^(depth-1)                                   │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Core Functions

  | Function | Description | Consciousness Indicator |
  |----------|-------------|-------------------------|
  | **Meta-Belief Formation** | believes(A, believes(B, X)) | No |
  | **Recursive Nesting** | Up to 5 levels deep | No |
  | **Dependency Graphs** | Bipolar argumentation | No |
  | **Self-Reference Detection** | Track self-referential structures | **Yes** |

  ## Key Concepts

  ### Second-Order Beliefs
  ```
  Level 1: "The door is open" (about world)
  Level 2: "I believe the door is open" (about belief)
  Level 2: "Alice believes the door is open" (about Alice's belief)
  Level 2: "Alice believes I believe the door is open" (nested)
  ```

  ### Justification Graphs
  Beliefs form a directed graph where:
  - **Support edges**: Belief A provides evidence for Belief B
  - **Attack edges**: Belief A contradicts Belief B
  - Enables argumentation framework analysis

  ### Depth Control
  | Depth | Example | Confidence Decay |
  |-------|---------|------------------|
  | 1 | "I believe X" | 1.0 |
  | 2 | "A believes I believe X" | 0.85 |
  | 3 | "I believe A believes I believe X" | 0.72 |
  | 4 | "B believes I believe A believes..." | 0.61 |
  | 5 | (max depth) | 0.52 |

  ## Self-Reference Detection (Consciousness Indicator)

  Self-referential beliefs where the agent models its own cognitive states
  are tracked as a key consciousness indicator. A belief is self-referential
  if `agent == :self` in meta-belief content.

  ## Usage Example

      # Build recursive beliefs
      iex> beliefs = [%{id: "b1", content: %{subject: :door, predicate: :is, value: :open}}]
      iex> {:ok, result} = RecursiveBelief.process(%{beliefs: beliefs}, %{agent_id: :self})
      iex> length(result.meta_beliefs) > 0
      true
      iex> result.self_referential_beliefs
      1

  ## Cross-References

  - `PrismaticNabla.Levels.BeliefFormation` - Level 1, provides base beliefs
  - `PrismaticNabla.Levels.EmotionalModulation` - Level 3, receives meta-beliefs
  - `PrismaticNabla.Core.ConsciousnessDetection` - Uses self-reference count
  - `PrismaticNabla.Levels.MetacognitiveEcho` - Level 6, deeper ToM

  ## Output Schema

  ```elixir
  {:ok, %{
    meta_beliefs: [...],               # Beliefs about beliefs
    belief_graph: %{
      nodes: [...],
      edges: [...],
      node_count: 10,
      edge_count: 15
    },
    total_beliefs: 15,
    meta_belief_count: 5,
    self_referential_beliefs: 3,       # Consciousness indicator
    max_recursion_depth: 3,
    confidence: 0.72
  }}
  ```

  See: NABLA-Infinity Architecture Specification, Section 1.2 (Recursive Belief)
  """

  @behaviour PrismaticNabla.Levels.LevelBehaviour

  @max_recursion_depth 5

  @impl true
  def level, do: 2

  @impl true
  def name, do: "Recursive Belief"

  @impl true
  def description do
    "Builds beliefs-about-beliefs and Theory of Mind structures"
  end

  @impl true
  def process(input, context) do
    context = context || %{}
    beliefs = extract_beliefs(input)

    case beliefs do
      [] ->
        {:ok,
         %{
           meta_beliefs: [],
           belief_graph: %{},
           self_referential_beliefs: 0,
           confidence: 0.0,
           metadata: %{warning: :no_beliefs_to_process}
         }}

      [_ | _] ->
        # Build meta-beliefs
        meta_beliefs = build_meta_beliefs(beliefs, context)

        # Construct belief graph
        belief_graph = construct_belief_graph(beliefs ++ meta_beliefs)

        # Detect self-referential structures (consciousness indicator)
        self_ref_count = count_self_referential(meta_beliefs)

        # Calculate recursion metrics
        max_depth = calculate_max_depth(meta_beliefs)

        avg_confidence = calculate_average_confidence(meta_beliefs)

        {:ok,
         %{
           meta_beliefs: meta_beliefs,
           belief_graph: belief_graph,
           total_beliefs: length(beliefs) + length(meta_beliefs),
           meta_belief_count: length(meta_beliefs),
           self_referential_beliefs: self_ref_count,
           max_recursion_depth: max_depth,
           confidence: avg_confidence,
           metadata: %{
             processed_at: DateTime.utc_now(),
             original_belief_count: length(beliefs)
           }
         }}
    end
  end

  @doc """
  Builds meta-beliefs (beliefs about beliefs).
  """
  @spec build_meta_beliefs([map()], map()) :: [map()]
  def build_meta_beliefs(beliefs, context) do
    max_depth = Map.get(context, :max_recursion_depth, @max_recursion_depth)
    agent_id = Map.get(context, :agent_id, :self)

    beliefs
    |> Enum.flat_map(&create_meta_belief(&1, agent_id, 1, max_depth))
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Constructs a belief dependency graph.
  """
  @spec construct_belief_graph([map()]) :: map()
  def construct_belief_graph(beliefs) do
    nodes = Enum.map(beliefs, &belief_to_node/1)

    edges =
      beliefs
      |> Enum.flat_map(&extract_edges/1)
      |> Enum.uniq()

    %{
      nodes: nodes,
      edges: edges,
      node_count: length(nodes),
      edge_count: length(edges)
    }
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{1 => %{beliefs: beliefs}}}), do: beliefs
  defp extract_beliefs(beliefs) when is_list(beliefs), do: beliefs
  defp extract_beliefs(_), do: []

  defp create_meta_belief(_belief, _agent_id, depth, max_depth) when depth > max_depth do
    nil
  end

  defp create_meta_belief(belief, agent_id, depth, max_depth) do
    now = DateTime.utc_now()
    belief_id = Map.get(belief, :id, generate_id())

    # Primary meta-belief: "I believe that [belief]"
    primary_meta = %{
      id: generate_id(),
      content: %{
        type: :meta_belief,
        agent: agent_id,
        about_belief: belief_id,
        proposition: "believes",
        nested_content: belief.content
      },
      level: 2,
      type: :meta,
      confidence: Map.get(belief, :confidence, 0.5) * 0.95,
      depth: depth,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [belief_id],
      timestamp: now,
      last_updated: now,
      metadata: %{
        source_belief: belief_id,
        recursion_depth: depth
      }
    }

    # Potentially create deeper meta-beliefs
    deeper_beliefs =
      if depth < max_depth and should_recurse?(belief) do
        create_meta_belief(primary_meta, agent_id, depth + 1, max_depth)
      else
        []
      end

    [primary_meta | List.wrap(deeper_beliefs)]
  end

  defp should_recurse?(belief) do
    # Only recurse on significant beliefs
    confidence = Map.get(belief, :confidence, 0.0)
    type = Map.get(belief, :type, :factual)

    confidence > 0.6 and type in [:factual, :meta, :goal]
  end

  defp belief_to_node(belief) do
    %{
      id: Map.get(belief, :id),
      type: Map.get(belief, :type, :unknown),
      confidence: Map.get(belief, :confidence, 0.5),
      depth: Map.get(belief, :depth, 0)
    }
  end

  defp extract_edges(belief) do
    belief_id = Map.get(belief, :id)
    derived_from = Map.get(belief, :derived_from, [])

    # Support edges from source beliefs
    support_edges =
      Enum.map(derived_from, fn source_id ->
        %{from: source_id, to: belief_id, type: :supports, weight: 1.0}
      end)

    # Attack edges from contradictions
    contradicting = Map.get(belief, :contradicting_signals, [])

    attack_edges =
      Enum.map(contradicting, fn signal ->
        source_id = Map.get(signal, :id, :unknown)
        %{from: source_id, to: belief_id, type: :attacks, weight: 0.5}
      end)

    support_edges ++ attack_edges
  end

  defp count_self_referential(meta_beliefs) do
    Enum.count(meta_beliefs, &is_self_referential?/1)
  end

  defp is_self_referential?(belief) do
    content = Map.get(belief, :content, %{})
    agent = Map.get(content, :agent, :unknown)

    # Self-referential if agent is modeling itself
    agent == :self or
      (is_map(content) and
         Map.get(content, :type) == :meta_belief and
         Map.get(content, :agent) == :self)
  end

  defp calculate_max_depth(meta_beliefs) do
    case meta_beliefs do
      [] ->
        0

      [_ | _] ->
        meta_beliefs
        |> Enum.map(&Map.get(&1, :depth, 0))
        |> Enum.max()
    end
  end

  defp calculate_average_confidence(beliefs) do
    case beliefs do
      [] ->
        0.0

      [_ | _] ->
        beliefs
        |> Enum.map(&Map.get(&1, :confidence, 0.5))
        |> Enum.sum()
        |> Kernel./(length(beliefs))
        |> Float.round(3)
    end
  end

  defp generate_id do
    "mbel-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end

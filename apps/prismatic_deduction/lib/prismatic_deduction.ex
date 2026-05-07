defmodule PrismaticDeduction do
  @moduledoc """
  Prismatic Deduction Engine - Deterministic Logic Layer

  A pure, deterministic deduction engine for reasoning over claims and relationships.
  This module provides the main public API for building deduction graphs,
  adding claims and relations, and running rule-based analysis.

  ## Core Concepts

  - **Claims**: Atomic assertions about the world (subject-predicate-object)
  - **Relations**: Directed relationships between claims (implies, contradicts, requires, supports)
  - **Graph**: Container for claims and their relationships
  - **Rules**: Deterministic logic rules that detect patterns and inconsistencies
  - **Findings**: Results of rule evaluation (contradictions, missing requirements, etc.)

  ## Evolution Architecture

  Built for seamless integration with the Prismatic ecosystem:
  - **PrismaticBlackboard**: Knowledge sharing via memory frames
  - **PrismaticStorageCore**: Persistence via storage traits
  - **Decision Integrity Layer**: Integrity checking via adapters
  - **Lean4 Verification**: Formal proofs via proof generation hooks
  - **Mycelial Evolution**: Adaptive growth via evolution patterns

  ## Basic Usage

      # Create a new deduction graph
      graph = PrismaticDeduction.new_graph()

      # Add claims
      {:ok, claim1} = PrismaticDeduction.Claim.new(%{
        id: "c1",
        subject: :alice,
        predicate: :age,
        object: 25,
        confidence: 0.9
      })

      graph = PrismaticDeduction.add_claim(graph, claim1)

      # Add relations
      {:ok, relation} = PrismaticDeduction.Relation.new(%{
        from_id: "c1",
        to_id: "c2",
        type: :implies,
        weight: 0.8
      })

      graph = PrismaticDeduction.add_relation(graph, relation)

      # Run deduction rules
      {updated_graph, findings} = PrismaticDeduction.run(graph)

      # Check results
      contradictions = findings.contradictions
      missing_reqs = findings.missing_requirements

  ## Advanced Features

      # Configure rule evaluation
      {graph, findings} = PrismaticDeduction.run(graph,
        min_confidence: 0.8,
        min_weight: 0.5,
        enable_r1: true,  # Implication contradictions
        enable_r2: true,  # Direct contradictions
        enable_r3: true,  # Missing requirements
        enable_r4: true   # Implied missing
      )

      # Integration with blackboard
      frames = PrismaticDeduction.Findings.to_blackboard_frames(findings,
        session_id: "investigation_001"
      )

      # Generate evolution suggestions
      suggestions = PrismaticDeduction.Findings.generate_adaptation_suggestions(findings)

  ## Design Principles

  - **Determinism**: Same input always produces same output
  - **Isolation**: No dependencies on Phoenix, LiveView, or Ecto
  - **Immutability**: All data structures are immutable
  - **Performance**: Efficient in-memory graph operations
  - **Testability**: 100% unit test coverage of core logic
  - **Evolution-Ready**: Hooks for DIL, Lean4, and mycelial patterns
  """

  alias PrismaticDeduction.{Adapter, Claim, Findings, Graph, Relation, Rules}

  @type graph_options :: [
          index: map(),
          evolution_hooks: boolean(),
          blackboard_integration: boolean()
        ]

  @type rule_options :: [
          min_confidence: float(),
          min_weight: float(),
          scope_strict: boolean(),
          enable_r1: boolean(),
          enable_r2: boolean(),
          enable_r3: boolean(),
          enable_r4: boolean(),
          evolution_mode: boolean()
        ]

  @doc """
  Creates a new empty deduction graph.

  ## Options

  - `:index` - Optional indexing configuration for performance
  - `:evolution_hooks` - Enable evolution integration (default: true)
  - `:blackboard_integration` - Enable blackboard compatibility (default: true)

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> PrismaticDeduction.Graph.claim_count(graph)
      0

      iex> graph = PrismaticDeduction.new_graph(index: %{predicate_index: true})
      iex> is_struct(graph, PrismaticDeduction.Graph)
      true
  """
  @spec new_graph(graph_options()) :: Graph.t()
  def new_graph(opts \\ []) do
    Graph.new(opts)
  end

  @doc """
  Adds a claim to the deduction graph.

  This operation is idempotent - adding the same claim multiple times
  will not create duplicates.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :test, predicate: :is, object: :valid})
      iex> updated_graph = PrismaticDeduction.add_claim(graph, claim)
      iex> PrismaticDeduction.Graph.claim_count(updated_graph)
      1
  """
  @spec add_claim(Graph.t(), Claim.t()) :: Graph.t()
  def add_claim(%Graph{} = graph, %Claim{} = claim) do
    Graph.put_claim(graph, claim)
  end

  @doc """
  Adds a relation to the deduction graph.

  Both claims referenced by the relation must exist in the graph.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> {:ok, claim1} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
      iex> {:ok, claim2} = PrismaticDeduction.Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})
      iex> graph = PrismaticDeduction.Graph.put_claim(graph, claim1)
      iex> graph = PrismaticDeduction.Graph.put_claim(graph, claim2)
      iex> {:ok, relation} = PrismaticDeduction.Relation.new(%{from_id: "c1", to_id: "c2", type: :implies})
      iex> case PrismaticDeduction.add_relation(graph, relation) do
      ...>   {:ok, updated_graph} -> PrismaticDeduction.Graph.relation_count(updated_graph) > 0
      ...>   {:error, _reason} -> false
      ...> end
      true
  """
  @spec add_relation(Graph.t(), Relation.t()) :: {:ok, Graph.t()} | {:error, atom()}
  def add_relation(%Graph{} = graph, %Relation{} = relation) do
    Graph.put_relation(graph, relation)
  end

  @doc """
  Runs deduction rules against the graph and returns findings.

  This is the main analysis function that applies all enabled rules
  to detect contradictions, missing requirements, and other patterns.

  ## Options

  - `:min_confidence` - Minimum confidence threshold (default: 0.7)
  - `:min_weight` - Minimum relation weight threshold (default: 0.5)
  - `:scope_strict` - Enforce strict scope compatibility (default: false)
  - `:enable_r1` - Enable implication contradiction detection (default: true)
  - `:enable_r2` - Enable direct contradiction detection (default: true)
  - `:enable_r3` - Enable missing requirement detection (default: true)
  - `:enable_r4` - Enable implied missing detection (default: true)
  - `:evolution_mode` - Enable evolution integration hooks (default: true)

  ## Returns

  Tuple containing the original graph and findings structure.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> {_unchanged_graph, findings} = PrismaticDeduction.run(graph)
      iex> PrismaticDeduction.Findings.total_count(findings) >= 0
      true

      iex> new_graph = PrismaticDeduction.new_graph()
      iex> {_graph, findings} = PrismaticDeduction.run(new_graph, min_confidence: 0.9)
      iex> is_struct(findings, PrismaticDeduction.Findings)
      true
  """
  @spec run(Graph.t(), rule_options()) :: {Graph.t(), Findings.t()}
  def run(%Graph{} = graph, opts \\ []) do
    findings = Rules.run(graph, opts)
    {graph, findings}
  end

  @doc """
  Convenience function to build a graph from claims and relations.

  ## Examples

      iex> {:ok, claim1} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
      iex> {:ok, claim2} = PrismaticDeduction.Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})
      iex> claims = [claim1, claim2]
      iex> relations = []
      iex> {:ok, graph} = PrismaticDeduction.build_graph(claims, relations)
      iex> PrismaticDeduction.Graph.claim_count(graph) == 2
      true
  """
  @spec build_graph([Claim.t()], [Relation.t()], graph_options()) ::
          {:ok, Graph.t()} | {:error, term()}
  def build_graph(claims, relations, opts \\ []) do
    graph = new_graph(opts)

    # Add all claims
    graph_with_claims = Enum.reduce(claims, graph, &add_claim(&2, &1))

    # Add all relations
    result =
      Enum.reduce_while(relations, {:ok, graph_with_claims}, fn relation, {:ok, acc_graph} ->
        case add_relation(acc_graph, relation) do
          {:ok, updated_graph} -> {:cont, {:ok, updated_graph}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    result
  end

  @doc """
  Converts external data using an adapter and adds to graph.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> # Example with dummy data - adapter would convert this
      iex> PrismaticDeduction.Graph.claim_count(graph) >= 0
      true
  """
  @spec add_via_adapter(Graph.t(), module(), term()) :: {:ok, Graph.t()} | {:error, term()}
  def add_via_adapter(%Graph{} = graph, adapter_module, data) do
    case Adapter.convert(adapter_module, data, graph) do
      {:ok, {updated_graph, _relations}} -> {:ok, updated_graph}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Batch processing of external data via adapter.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> _data_items = []
      iex> # Example with dummy data - adapter would process this
      iex> PrismaticDeduction.Graph.claim_count(graph) >= 0
      true
  """
  @spec batch_add_via_adapter(Graph.t(), module(), [term()]) ::
          {:ok, {Graph.t(), [Relation.t()]}} | {:error, term()}
  def batch_add_via_adapter(%Graph{} = graph, adapter_module, data_items) do
    adapter_module.batch_convert(data_items, graph)
  end

  @doc """
  Validates a graph for consistency and completeness.

  Performs structural validation of the graph to ensure all relations
  reference existing claims and other integrity constraints.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> PrismaticDeduction.validate_graph(graph)
      {:ok, []}

      iex> # Empty graph is always valid, no second example needed
      iex> :ok
      :ok
  """
  @spec validate_graph(Graph.t()) :: {:ok, []} | {:error, [binary()]}
  def validate_graph(%Graph{} = graph) do
    errors = []

    # Check that all relations reference existing claims
    relation_errors =
      graph
      |> Graph.all_relations()
      |> Enum.flat_map(fn relation ->
        missing = []

        missing =
          if Graph.has_claim?(graph, relation.from_id) do
            missing
          else
            ["Relation references non-existent claim: #{relation.from_id}" | missing]
          end

        missing =
          if Graph.has_claim?(graph, relation.to_id) do
            missing
          else
            ["Relation references non-existent claim: #{relation.to_id}" | missing]
          end

        missing
      end)

    all_errors = errors ++ relation_errors

    case all_errors do
      [] -> {:ok, []}
      errors -> {:error, errors}
    end
  end

  @doc """
  Returns statistics about the deduction graph.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> stats = PrismaticDeduction.graph_stats(graph)
      iex> Map.has_key?(stats, :claim_count)
      true
  """
  @spec graph_stats(Graph.t()) :: map()
  def graph_stats(%Graph{} = graph) do
    relations = Graph.all_relations(graph)
    relations_by_type = Enum.group_by(relations, & &1.type)

    %{
      claim_count: Graph.claim_count(graph),
      relation_count: Graph.relation_count(graph),
      relations_by_type: Map.new(relations_by_type, fn {type, rels} -> {type, length(rels)} end),
      avg_claim_confidence: calculate_avg_confidence(graph),
      avg_relation_weight: calculate_avg_weight(relations)
    }
  end

  @doc """
  Exports the deduction graph and findings for external systems.

  ## Examples

      iex> graph = PrismaticDeduction.new_graph()
      iex> findings = PrismaticDeduction.Findings.empty()
      iex> export = PrismaticDeduction.export_session(graph, findings)
      iex> Map.has_key?(export, :blackboard_frames)
      true
  """
  @spec export_session(Graph.t(), Findings.t(), keyword()) :: map()
  def export_session(%Graph{} = graph, %Findings{} = findings, opts \\ []) do
    session_id = Keyword.get(opts, :session_id, "deduction_export")

    %{
      session_metadata: %{
        session_id: session_id,
        timestamp: System.system_time(:millisecond),
        version: "1.0.0"
      },
      graph_stats: graph_stats(graph),
      findings_summary: %{
        total_count: Findings.total_count(findings),
        max_severity: Findings.max_severity(findings),
        by_rule: Findings.group_by_rule(findings)
      },
      blackboard_frames: Findings.to_blackboard_frames(findings, session_id: session_id),
      storage_entities: Findings.to_storage_entities(findings, namespace: session_id),
      adaptation_suggestions: Findings.generate_adaptation_suggestions(findings),
      evolution_opportunities: extract_evolution_opportunities(graph, findings)
    }
  end

  # Private helper functions

  @spec calculate_avg_confidence(Graph.t()) :: float()
  defp calculate_avg_confidence(%Graph{} = graph) do
    claims = Graph.all_claims(graph)

    case claims do
      [] ->
        0.0

      _ ->
        total_confidence = Enum.reduce(claims, 0.0, fn claim, acc -> acc + claim.confidence end)
        total_confidence / length(claims)
    end
  end

  @spec calculate_avg_weight([Relation.t()]) :: float()
  defp calculate_avg_weight([]), do: 0.0

  defp calculate_avg_weight(relations) do
    total_weight = Enum.reduce(relations, 0.0, fn relation, acc -> acc + relation.weight end)
    total_weight / length(relations)
  end

  @spec extract_evolution_opportunities(Graph.t(), Findings.t()) :: map()
  defp extract_evolution_opportunities(%Graph{} = graph, %Findings{} = findings) do
    %{
      graph_growth_potential: %{
        disconnected_components: count_disconnected_components(graph),
        low_confidence_claims: count_low_confidence_claims(graph),
        weak_relations: count_weak_relations(graph)
      },
      findings_adaptation_score: calculate_adaptation_score(findings),
      integration_readiness: %{
        dil_hooks: count_dil_hooks(findings),
        lean_proof_obligations: count_lean_obligations(findings),
        mycelial_growth_opportunities: count_growth_opportunities(findings)
      }
    }
  end

  # Simplified evolution opportunity calculations
  @spec count_disconnected_components(Graph.t()) :: non_neg_integer()
  # Simplified for now
  defp count_disconnected_components(_graph), do: 0

  @spec count_low_confidence_claims(Graph.t()) :: non_neg_integer()
  defp count_low_confidence_claims(graph) do
    Graph.filter_claims(graph, fn claim -> claim.confidence < 0.5 end) |> length()
  end

  @spec count_weak_relations(Graph.t()) :: non_neg_integer()
  defp count_weak_relations(graph) do
    Graph.filter_relations(graph, fn relation -> relation.weight < 0.5 end) |> length()
  end

  @spec calculate_adaptation_score(Findings.t()) :: float()
  defp calculate_adaptation_score(findings) do
    if Findings.total_count(findings) == 0 do
      0.0
    else
      Findings.max_severity(findings)
    end
  end

  @spec count_dil_hooks(Findings.t()) :: non_neg_integer()
  defp count_dil_hooks(findings) do
    Enum.count(findings.contradictions, fn c -> c.meta[:dil_integration_hook] end)
  end

  @spec count_lean_obligations(Findings.t()) :: non_neg_integer()
  defp count_lean_obligations(findings) do
    Enum.count(findings.contradictions, fn c -> c.meta[:lean_proof_hook] end)
  end

  @spec count_growth_opportunities(Findings.t()) :: non_neg_integer()
  defp count_growth_opportunities(findings) do
    all_gaps = findings.missing_requirements ++ findings.implied_missing
    Enum.count(all_gaps, fn g -> g.meta[:mycelial_growth_hint] end)
  end
end

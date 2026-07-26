defmodule PrismaticDeduction.Rules do
  @moduledoc """
  Deterministic rule engine for deduction over claim graphs.

  This module implements pure, deterministic rules that analyze claim graphs
  and produce findings about contradictions, missing requirements, and implied
  relationships. Rules respect scope boundaries and confidence/weight thresholds.

  ## Evolution Architecture

  This module is designed for future integration with:
  - Decision Integrity Layer (DIL) - via protocol adapters
  - Lean4 formal verification - via proof generation hooks
  - Mycelial evolution patterns - via extensible rule registry

  ## Core Rules

  - R1: Implication Contradiction - A implies B, but ¬B exists with sufficient confidence
  - R2: Direct Contradiction - A contradicts B directly
  - R3: Missing Requirement - A requires B, but B is missing
  - R4: Implied Missing - A implies B, but B is missing (softer than requires)

  ## Scope Handling

  Rules only apply within compatible scopes:
  - :global scope is compatible with any scope
  - Identical scopes are compatible
  - Different non-global scopes are incompatible
  """

  alias PrismaticDeduction.{Claim, Findings, Graph, Relation}

  @type rule_options :: [
          min_confidence: float(),
          min_weight: float(),
          scope_strict: boolean(),
          enable_r1: boolean(),
          enable_r2: boolean(),
          enable_r3: boolean(),
          enable_r4: boolean()
        ]

  @doc """
  Runs all enabled rules against a graph and returns findings.

  ## Options

  - `min_confidence`: Minimum confidence threshold (default: 0.7)
  - `min_weight`: Minimum relation weight threshold (default: 0.5)
  - `scope_strict`: Whether to enforce strict scope compatibility (default: false)
  - `enable_r1` to `enable_r4`: Enable specific rules (default: all true)

  ## Examples

      iex> graph = build_sample_graph()
      iex> findings = PrismaticDeduction.Rules.run(graph, min_confidence: 0.8)
      iex> length(findings.contradictions) >= 0
      true
  """
  @spec run(Graph.t(), rule_options()) :: Findings.t()
  def run(%Graph{} = graph, opts \\ []) do
    opts = normalize_options(opts)

    findings = Findings.empty()

    findings
    |> maybe_apply_rule(graph, opts, :enable_r1, &rule_implication_contradiction/3)
    |> maybe_apply_rule(graph, opts, :enable_r2, &rule_direct_contradiction/3)
    |> maybe_apply_rule(graph, opts, :enable_r3, &rule_missing_requirement/3)
    |> maybe_apply_rule(graph, opts, :enable_r4, &rule_implied_missing/3)
  end

  @doc """
  Rule R1: Implication Contradiction

  Detects when A implies B, but ¬B exists with sufficient confidence.
  This creates a logical contradiction in the system.

  Evolution Hook: Future integration with Lean4 contradiction proofs.
  """
  @spec rule_implication_contradiction(Graph.t(), rule_options(), Findings.t()) :: Findings.t()
  def rule_implication_contradiction(%Graph{} = graph, opts, %Findings{} = findings) do
    implications = Graph.relations_of_type(graph, :implies)
    min_confidence = Keyword.get(opts, :min_confidence)
    min_weight = Keyword.get(opts, :min_weight)

    contradictions =
      for %Relation{from_id: from_id, to_id: to_id, weight: weight} = relation <- implications,
          weight >= min_weight,
          {:ok, from_claim} <- [Graph.get_claim(graph, from_id)],
          {:ok, to_claim} <- [Graph.get_claim(graph, to_id)],
          from_claim.confidence >= min_confidence,
          # Look for negation of the target claim
          neg_claim <- find_negation_claims(graph, to_claim),
          neg_claim.confidence >= min_confidence,
          Claim.compatible_scope?(from_claim, neg_claim) do
        %{
          type: :implication_contradiction,
          source_id: from_id,
          target_id: to_id,
          conflict_id: neg_claim.id,
          reason: "#{from_id} implies #{to_id}, but ¬#{to_id} exists as #{neg_claim.id}",
          severity: calculate_severity(from_claim.confidence, weight, neg_claim.confidence),
          rule: "R1",
          relation: relation,
          meta: %{
            lean_proof_hook: true,
            evolution_pattern: :contradiction_detection
          }
        }
      end

    %{findings | contradictions: findings.contradictions ++ contradictions}
  end

  @doc """
  Rule R2: Direct Contradiction

  Detects when A directly contradicts B.
  """
  @spec rule_direct_contradiction(Graph.t(), rule_options(), Findings.t()) :: Findings.t()
  def rule_direct_contradiction(%Graph{} = graph, opts, %Findings{} = findings) do
    contradictions_relations = Graph.relations_of_type(graph, :contradicts)
    min_confidence = Keyword.get(opts, :min_confidence)
    min_weight = Keyword.get(opts, :min_weight)

    contradictions =
      for %Relation{from_id: from_id, to_id: to_id, weight: weight} = relation <-
            contradictions_relations,
          weight >= min_weight,
          {:ok, from_claim} <- [Graph.get_claim(graph, from_id)],
          {:ok, to_claim} <- [Graph.get_claim(graph, to_id)],
          from_claim.confidence >= min_confidence,
          to_claim.confidence >= min_confidence,
          Claim.compatible_scope?(from_claim, to_claim) do
        %{
          type: :direct_contradiction,
          source_id: from_id,
          target_id: to_id,
          reason: "#{from_id} directly contradicts #{to_id}",
          severity: calculate_severity(from_claim.confidence, weight, to_claim.confidence),
          rule: "R2",
          relation: relation,
          meta: %{
            dil_integration_hook: true,
            evolution_pattern: :direct_conflict
          }
        }
      end

    %{findings | contradictions: findings.contradictions ++ contradictions}
  end

  @doc """
  Rule R3: Missing Requirement

  Detects when A requires B, but B is missing from the graph.
  """
  @spec rule_missing_requirement(Graph.t(), rule_options(), Findings.t()) :: Findings.t()
  def rule_missing_requirement(%Graph{} = graph, opts, %Findings{} = findings) do
    requirements = Graph.relations_of_type(graph, :requires)
    min_confidence = Keyword.get(opts, :min_confidence)
    min_weight = Keyword.get(opts, :min_weight)

    missing_requirements =
      for %Relation{from_id: from_id, to_id: to_id, weight: weight} = relation <- requirements,
          weight >= min_weight,
          {:ok, from_claim} <- [Graph.get_claim(graph, from_id)],
          from_claim.confidence >= min_confidence,
          not Graph.has_claim?(graph, to_id) do
        %{
          type: :missing_requirement,
          source_id: from_id,
          missing_id: to_id,
          reason: "#{from_id} requires #{to_id}, but #{to_id} is missing",
          severity: calculate_requirement_severity(from_claim.confidence, weight),
          rule: "R3",
          relation: relation,
          meta: %{
            mycelial_growth_hint: true,
            evolution_pattern: :requirement_gap
          }
        }
      end

    %{findings | missing_requirements: findings.missing_requirements ++ missing_requirements}
  end

  @doc """
  Rule R4: Implied Missing

  Detects when A implies B, but B is missing (softer than requirement).
  """
  @spec rule_implied_missing(Graph.t(), rule_options(), Findings.t()) :: Findings.t()
  def rule_implied_missing(%Graph{} = graph, opts, %Findings{} = findings) do
    implications = Graph.relations_of_type(graph, :implies)
    min_confidence = Keyword.get(opts, :min_confidence)
    min_weight = Keyword.get(opts, :min_weight)

    implied_missing =
      for %Relation{from_id: from_id, to_id: to_id, weight: weight} = relation <- implications,
          weight >= min_weight,
          {:ok, from_claim} <- [Graph.get_claim(graph, from_id)],
          from_claim.confidence >= min_confidence,
          not Graph.has_claim?(graph, to_id) do
        %{
          type: :implied_missing,
          source_id: from_id,
          missing_id: to_id,
          reason: "#{from_id} implies #{to_id}, but #{to_id} is missing",
          severity: calculate_implication_severity(from_claim.confidence, weight),
          rule: "R4",
          relation: relation,
          meta: %{
            suggestion_weight: weight * from_claim.confidence,
            evolution_pattern: :implication_gap
          }
        }
      end

    %{findings | implied_missing: findings.implied_missing ++ implied_missing}
  end

  # Evolution Integration Hooks
  # ===========================

  @doc """
  Future hook for DIL integration.
  Converts findings to Decision Integrity Layer format.
  """
  @spec to_dil_format(Findings.t()) :: map()
  def to_dil_format(%Findings{} = findings) do
    %{
      decision_conflicts: findings.contradictions,
      integrity_gaps: findings.missing_requirements ++ findings.implied_missing,
      meta: %{
        source: :prismatic_deduction,
        evolution_ready: true,
        lean_verification_pending: true
      }
    }
  end

  @doc """
  Future hook for Lean4 proof generation.
  Generates proof obligations for formal verification.
  """
  @spec generate_lean_proofs(Findings.t()) :: [map()]
  def generate_lean_proofs(%Findings{} = findings) do
    for contradiction <- findings.contradictions,
        contradiction.meta[:lean_proof_hook] == true do
      %{
        type: :contradiction_proof,
        premises: [contradiction.source_id, contradiction.target_id],
        conclusion: false,
        rule: contradiction.rule,
        lean_theorem:
          "theorem contradiction_#{contradiction.source_id}_#{contradiction.target_id} : False := sorry"
      }
    end
  end

  @doc """
  Future hook for mycelial evolution patterns.
  Identifies growth and adaptation opportunities.
  """
  @spec identify_evolution_patterns(Findings.t()) :: [map()]
  def identify_evolution_patterns(%Findings{} = findings) do
    patterns = []

    # Contradiction patterns suggest need for conflict resolution mechanisms
    contradiction_patterns =
      for contradiction <- findings.contradictions do
        %{
          pattern: contradiction.meta[:evolution_pattern],
          opportunity: :conflict_resolution,
          priority: contradiction.severity,
          adaptation_hint:
            "Implement mediation logic for #{contradiction.source_id} <-> #{contradiction.target_id}"
        }
      end

    # Gap patterns suggest knowledge expansion opportunities
    gap_patterns =
      for gap <- findings.missing_requirements ++ findings.implied_missing do
        %{
          pattern: gap.meta[:evolution_pattern],
          opportunity: :knowledge_expansion,
          priority: gap.severity,
          adaptation_hint: "Consider acquiring #{gap.missing_id} to complete reasoning chain"
        }
      end

    patterns ++ contradiction_patterns ++ gap_patterns
  end

  # Private Helper Functions
  # ========================

  @spec normalize_options(rule_options()) :: keyword()
  defp normalize_options(opts) do
    Keyword.merge(
      [
        min_confidence: 0.7,
        min_weight: 0.5,
        scope_strict: false,
        enable_r1: true,
        enable_r2: true,
        enable_r3: true,
        enable_r4: true
      ],
      opts
    )
  end

  @spec maybe_apply_rule(Findings.t(), Graph.t(), keyword(), atom(), function()) :: Findings.t()
  defp maybe_apply_rule(findings, graph, opts, enable_key, rule_func) do
    if opts[enable_key] do
      rule_func.(graph, opts, findings)
    else
      findings
    end
  end

  @spec find_negation_claims(Graph.t(), Claim.t()) :: [Claim.t()]
  defp find_negation_claims(%Graph{} = graph, %Claim{} = target_claim) do
    Graph.filter_claims(graph, fn claim ->
      same_content?(claim, target_claim) and opposite_polarity?(claim, target_claim)
    end)
  end

  @spec same_content?(Claim.t(), Claim.t()) :: boolean()
  defp same_content?(%Claim{subject: s, predicate: p, object: o}, %Claim{
         subject: s,
         predicate: p,
         object: o
       }),
       do: true

  defp same_content?(_, _), do: false

  @spec opposite_polarity?(Claim.t(), Claim.t()) :: boolean()
  defp opposite_polarity?(%Claim{polarity: :pos}, %Claim{polarity: :neg}), do: true
  defp opposite_polarity?(%Claim{polarity: :neg}, %Claim{polarity: :pos}), do: true
  defp opposite_polarity?(_, _), do: false

  @spec calculate_severity(float(), float(), float()) :: float()
  defp calculate_severity(conf1, weight, conf2) do
    (conf1 + conf2) * weight / 2
  end

  @spec calculate_requirement_severity(float(), float()) :: float()
  defp calculate_requirement_severity(confidence, weight) do
    confidence * weight
  end

  @spec calculate_implication_severity(float(), float()) :: float()
  defp calculate_implication_severity(confidence, weight) do
    # Slightly lower than requirements
    confidence * weight * 0.8
  end
end

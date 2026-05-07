defmodule PrismaticDeduction.Lean4.TheoremGenerator do
  @moduledoc """
  Generates Lean4-compatible theorem statements and proof obligations from deduction findings.

  This module bridges the Prismatic Deduction Engine with Lean4 formal verification,
  enabling mathematical proofs of logical contradictions and implications.

  ## Features

  - Generates Lean4 theorem statements from contradictions
  - Creates proof obligations for formal verification
  - Exports findings in Lean4-compatible format
  - Supports incremental proof generation

  ## Architecture

  The generator follows the Curry-Howard correspondence:
  - Claims map to propositions
  - Relations map to logical connectives
  - Contradictions map to proof obligations of `False`

  ## Example

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> lean_code = PrismaticDeduction.Lean4.TheoremGenerator.generate(findings)
      iex> is_binary(lean_code)
      true
  """

  alias PrismaticDeduction.{Claim, Findings, Graph, Relation}

  @type lean_theorem :: %{
          name: String.t(),
          statement: String.t(),
          proof_sketch: String.t(),
          premises: [String.t()],
          conclusion: String.t(),
          rule: String.t()
        }

  @type generation_options :: [
          namespace: String.t(),
          include_imports: boolean(),
          include_axioms: boolean(),
          proof_style: :sorry | :tactic | :term
        ]

  @doc """
  Generates Lean4 code from deduction findings.

  ## Options

  - `:namespace` - Lean4 namespace for generated code (default: "PrismaticDeduction")
  - `:include_imports` - Include standard imports (default: true)
  - `:include_axioms` - Include axiom declarations for claims (default: true)
  - `:proof_style` - Proof completion style: `:sorry`, `:tactic`, or `:term` (default: `:sorry`)

  ## Examples

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> code = PrismaticDeduction.Lean4.TheoremGenerator.generate(findings)
      iex> String.contains?(code, "namespace")
      true
  """
  @spec generate(Findings.t(), generation_options()) :: String.t()
  def generate(%Findings{} = findings, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, "PrismaticDeduction")
    include_imports = Keyword.get(opts, :include_imports, true)
    include_axioms = Keyword.get(opts, :include_axioms, true)
    proof_style = Keyword.get(opts, :proof_style, :sorry)

    sections = []

    # Header with imports and documentation
    sections =
      if include_imports do
        [generate_imports(findings, namespace, proof_style) | sections]
      else
        sections
      end

    # Namespace opening
    sections = [generate_namespace_open(namespace) | sections]

    # Axioms for referenced claims
    sections =
      if include_axioms do
        axioms = generate_axioms_from_findings(findings)
        [axioms | sections]
      else
        sections
      end

    # Generate theorems for contradictions
    contradiction_theorems =
      findings.contradictions
      |> Enum.map(&generate_contradiction_theorem(&1, proof_style))

    sections = sections ++ contradiction_theorems

    # Generate lemmas for implications
    implication_lemmas =
      findings.implied_missing
      |> Enum.map(&generate_implication_lemma(&1, proof_style))

    sections = sections ++ implication_lemmas

    # Namespace closing
    sections = sections ++ [generate_namespace_close(namespace)]

    # Join all sections
    sections
    |> Enum.reverse()
    |> Enum.join("\n\n")
  end

  @doc """
  Generates individual theorem structures from contradictions.

  ## Examples

      iex> contradiction = %{
      ...>   source_id: "c1",
      ...>   target_id: "c2",
      ...>   conflict_id: "c3",
      ...>   rule: "R1",
      ...>   meta: %{}
      ...> }
      iex> theorem = PrismaticDeduction.Lean4.TheoremGenerator.contradiction_to_theorem(contradiction)
      iex> is_map(theorem)
      true
  """
  @spec contradiction_to_theorem(map()) :: lean_theorem()
  def contradiction_to_theorem(contradiction) do
    source = sanitize_id(contradiction.source_id)
    target = sanitize_id(contradiction.target_id)
    conflict = sanitize_id(Map.get(contradiction, :conflict_id, "unknown"))

    %{
      name: "contradiction_#{source}_#{target}",
      statement: build_contradiction_statement(contradiction),
      proof_sketch: "Follows from #{contradiction.rule} rule application",
      premises: [source, target, conflict],
      conclusion: "False",
      rule: contradiction.rule
    }
  end

  @doc """
  Generates proof obligations from findings.

  Proof obligations are statements that need formal verification.

  ## Examples

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> obligations = PrismaticDeduction.Lean4.TheoremGenerator.generate_proof_obligations(findings)
      iex> is_list(obligations)
      true
  """
  @spec generate_proof_obligations(Findings.t()) :: [map()]
  def generate_proof_obligations(%Findings{} = findings) do
    # Contradiction proof obligations
    contradiction_obligations =
      for contradiction <- findings.contradictions do
        %{
          type: :contradiction,
          priority: :high,
          theorem: contradiction_to_theorem(contradiction),
          verification_status: :pending,
          meta: %{
            original_finding: contradiction,
            generated_at: DateTime.utc_now()
          }
        }
      end

    # Missing requirement proof obligations
    requirement_obligations =
      for req <- findings.missing_requirements do
        %{
          type: :missing_requirement,
          priority: :medium,
          statement:
            "Required claim #{req.missing_id} for #{req.source_id} does not exist in knowledge base",
          verification_status: :pending,
          meta: %{
            original_finding: req,
            generated_at: DateTime.utc_now()
          }
        }
      end

    contradiction_obligations ++ requirement_obligations
  end

  @doc """
  Exports a graph to Lean4 axiom declarations.

  ## Examples

      iex> graph = PrismaticDeduction.Graph.new()
      iex> code = PrismaticDeduction.Lean4.TheoremGenerator.graph_to_axioms(graph)
      iex> is_binary(code)
      true
  """
  @spec graph_to_axioms(Graph.t()) :: String.t()
  def graph_to_axioms(%Graph{} = graph) do
    claims = Graph.all_claims(graph)

    claim_axioms =
      claims
      |> Enum.map(&claim_to_axiom/1)
      |> Enum.join("\n")

    relations = Graph.all_relations(graph)

    relation_axioms =
      relations
      |> Enum.map(&relation_to_axiom/1)
      |> Enum.join("\n")

    """
    -- Claim Axioms
    #{claim_axioms}

    -- Relation Axioms
    #{relation_axioms}
    """
  end

  @doc """
  Validates that generated Lean4 code has required documentation elements.

  Checks for:
  - File-level header comment (`/-` ... `-/`)
  - Generator attribution
  - Generation timestamp
  - Namespace declaration
  - Doc strings on theorems/lemmas (`/--` ... `-/`)

  ## Examples

      iex> code = "/-\\nGenerator: Test\\nGenerated: 2026-01-01\\n-/\\nnamespace Test\\n/-- doc -/\\ntheorem t : True := by sorry\\nend Test"
      iex> PrismaticDeduction.Lean4.TheoremGenerator.validate_documentation(code)
      {:ok, %{header: true, generator: true, timestamp: true, namespace: true, doc_strings: 1}}

      iex> PrismaticDeduction.Lean4.TheoremGenerator.validate_documentation("")
      {:error, :empty_code}
  """
  @spec validate_documentation(String.t()) ::
          {:ok, map()} | {:error, atom() | {atom(), [atom()]}}
  def validate_documentation(""), do: {:error, :empty_code}
  def validate_documentation(nil), do: {:error, :nil_code}

  def validate_documentation(code) when is_binary(code) do
    checks = %{
      header: String.contains?(code, "/-"),
      generator: String.contains?(code, "Generator") or String.contains?(code, "Generated"),
      timestamp:
        Regex.match?(~r/\d{4}-\d{2}-\d{2}/, code) or String.contains?(code, "Generated:"),
      namespace: String.contains?(code, "namespace"),
      doc_strings: length(Regex.scan(~r{/--}, code))
    }

    missing =
      [:header, :generator, :timestamp, :namespace]
      |> Enum.reject(fn key -> Map.get(checks, key) end)

    if missing == [] do
      {:ok, checks}
    else
      {:error, {:missing_documentation, missing}}
    end
  end

  @doc """
  Validates that generated Lean4 code is syntactically plausible.

  Note: This is a structural check, not a full Lean4 parser.

  ## Examples

      iex> PrismaticDeduction.Lean4.TheoremGenerator.validate_syntax("theorem test : True := trivial")
      {:ok, :valid}

      iex> PrismaticDeduction.Lean4.TheoremGenerator.validate_syntax("")
      {:error, :empty_code}
  """
  @spec validate_syntax(String.t()) :: {:ok, :valid} | {:error, atom()}
  def validate_syntax(""), do: {:error, :empty_code}
  def validate_syntax(nil), do: {:error, :nil_code}

  def validate_syntax(code) when is_binary(code) do
    cond do
      not balanced_delimiters?(code) ->
        {:error, :unbalanced_delimiters}

      String.contains?(code, ["theorem", "def", "axiom", "namespace"]) or String.trim(code) == "" ->
        {:ok, :valid}

      true ->
        {:ok, :valid}
    end
  end

  # Private helpers

  @spec generate_imports(Findings.t(), String.t(), atom()) :: String.t()
  defp generate_imports(%Findings{} = findings, namespace, proof_style) do
    contradiction_count = length(findings.contradictions)
    missing_req_count = length(findings.missing_requirements)
    implied_missing_count = length(findings.implied_missing)
    total_obligations = contradiction_count + missing_req_count + implied_missing_count

    claim_ids =
      (findings.contradictions
       |> Enum.flat_map(fn c -> [c.source_id, c.target_id, Map.get(c, :conflict_id)] end)) ++
        (findings.missing_requirements |> Enum.flat_map(fn r -> [r.source_id, r.missing_id] end)) ++
        (findings.implied_missing |> Enum.flat_map(fn i -> [i.source_id, i.missing_id] end))

    unique_claims = claim_ids |> Enum.reject(&is_nil/1) |> Enum.uniq()

    rules_used =
      (findings.contradictions |> Enum.map(& &1.rule)) ++
        (findings.missing_requirements |> Enum.map(& &1.rule)) ++
        (findings.implied_missing |> Enum.map(& &1.rule))

    unique_rules = rules_used |> Enum.uniq() |> Enum.sort()

    """
    /-
    ============================================================================
    PrismaticDeduction Lean4 Formal Verification Output
    ============================================================================

    Generator:    PrismaticDeduction.Lean4.TheoremGenerator
    Generated:    #{DateTime.utc_now() |> DateTime.to_iso8601()}
    Namespace:    #{namespace}
    Proof Style:  #{proof_style}

    --- Findings Summary ---
    Contradictions:       #{contradiction_count}
    Missing Requirements: #{missing_req_count}
    Implied Missing:      #{implied_missing_count}
    Total Obligations:    #{total_obligations}

    --- Referenced Claims (#{length(unique_claims)}) ---
    #{Enum.map_join(unique_claims, "\n", fn id -> "  - #{id}" end)}

    --- Deduction Rules Applied ---
    #{Enum.map_join(unique_rules, "\n", fn r -> "  - #{r}" end)}

    --- Architecture ---
    This file follows the Curry-Howard correspondence:
      - Claims map to propositions (axioms)
      - Relations map to logical connectives
      - Contradictions map to proof obligations of `False`
      - Implication gaps map to lemmas requiring construction

    Each theorem/lemma includes:
      - Doc string with rule name and human-readable reason
      - Source claim identifiers in the type signature
      - Proof stub (#{proof_style}) for incremental verification

    --- Verification Status ---
    All theorems are generated with `sorry` proof stubs by default.
    Replace `sorry` with actual proofs for formal verification.
    Use `lake build` to type-check proofs against Lean4/Mathlib.
    -/

    import Mathlib.Logic.Basic
    import Mathlib.Tactic
    """
  end

  @spec generate_namespace_open(String.t()) :: String.t()
  defp generate_namespace_open(namespace) do
    "namespace #{namespace}"
  end

  @spec generate_namespace_close(String.t()) :: String.t()
  defp generate_namespace_close(namespace) do
    "end #{namespace}"
  end

  @spec generate_axioms_from_findings(Findings.t()) :: String.t()
  defp generate_axioms_from_findings(%Findings{} = findings) do
    # Collect all referenced claim IDs
    claim_ids =
      (findings.contradictions
       |> Enum.flat_map(fn c ->
         [c.source_id, c.target_id, Map.get(c, :conflict_id)]
       end)) ++
        (findings.missing_requirements |> Enum.flat_map(fn r -> [r.source_id, r.missing_id] end)) ++
        (findings.implied_missing |> Enum.flat_map(fn i -> [i.source_id, i.missing_id] end))

    claim_ids
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.map(fn id ->
      safe_id = sanitize_id(id)
      "axiom #{safe_id} : Prop"
    end)
    |> Enum.join("\n")
  end

  @spec generate_contradiction_theorem(map(), atom()) :: String.t()
  defp generate_contradiction_theorem(contradiction, proof_style) do
    source = sanitize_id(contradiction.source_id)
    target = sanitize_id(contradiction.target_id)
    conflict = sanitize_id(Map.get(contradiction, :conflict_id, target))
    severity = Map.get(contradiction, :severity, "unknown")
    type_desc = contradiction_type_description(Map.get(contradiction, :type))

    proof = generate_proof(proof_style)

    """
    /--
    Contradiction Proof Obligation

    Rule:     #{contradiction.rule}
    Reason:   #{contradiction.reason}
    Type:     #{type_desc}
    Severity: #{severity}
    Source:   #{contradiction.source_id}
    Target:   #{contradiction.target_id}
    Conflict: #{Map.get(contradiction, :conflict_id, "N/A")}

    This theorem states that holding all three propositions simultaneously
    leads to a logical contradiction (False). A valid proof must demonstrate
    the incompatibility of these claims within the deduction graph.
    -/
    theorem contradiction_#{source}_#{target} :
      #{source} -> #{target} -> #{conflict} -> False := #{proof}
    """
  end

  @spec generate_implication_lemma(map(), atom()) :: String.t()
  defp generate_implication_lemma(implication, proof_style) do
    source = sanitize_id(implication.source_id)
    missing = sanitize_id(implication.missing_id)
    severity = Map.get(implication, :severity, "unknown")

    proof = generate_proof(proof_style)

    """
    /--
    Implication Gap Proof Obligation

    Rule:     #{implication.rule}
    Reason:   #{implication.reason}
    Severity: #{severity}
    Source:   #{implication.source_id}
    Missing:  #{implication.missing_id}

    This lemma states that the source proposition implies the missing
    proposition. A valid proof must construct the missing claim from
    the source claim, demonstrating the logical implication holds.
    -/
    lemma implication_gap_#{source}_#{missing} :
      #{source} -> #{missing} := #{proof}
    """
  end

  @spec generate_proof(atom()) :: String.t()
  defp generate_proof(:sorry), do: "by sorry"
  defp generate_proof(:tactic), do: "by\n    intro h1 h2 h3\n    sorry"
  defp generate_proof(:term), do: "fun _ _ _ => sorry"

  @spec claim_to_axiom(Claim.t()) :: String.t()
  defp claim_to_axiom(%Claim{} = claim) do
    safe_id = sanitize_id(claim.id)
    polarity = if claim.polarity == :pos, do: "", else: "Not"
    confidence = Float.round(claim.confidence, 2)

    "axiom #{safe_id} : Prop  -- #{polarity}(#{claim.subject}.#{claim.predicate} = #{inspect(claim.object)}) [confidence: #{confidence}]"
  end

  @spec relation_to_axiom(Relation.t()) :: String.t()
  defp relation_to_axiom(%Relation{} = relation) do
    from = sanitize_id(relation.from_id)
    to = sanitize_id(relation.to_id)
    weight = Float.round(relation.weight, 2)

    case relation.type do
      :implies ->
        "axiom rel_#{from}_implies_#{to} : #{from} -> #{to}  -- [weight: #{weight}]"

      :contradicts ->
        "axiom rel_#{from}_contradicts_#{to} : #{from} -> #{to} -> False  -- [weight: #{weight}]"

      :requires ->
        "axiom rel_#{from}_requires_#{to} : #{from} -> #{to}  -- [weight: #{weight}]"

      :supports ->
        "axiom rel_#{from}_supports_#{to} : #{from} -> #{to}  -- [weight: #{weight}]"
    end
  end

  @spec build_contradiction_statement(map()) :: String.t()
  defp build_contradiction_statement(contradiction) do
    case contradiction.type do
      :implication_contradiction ->
        "Implication chain leads to contradiction"

      :direct_contradiction ->
        "Direct contradiction between claims"

      _ ->
        "Logical contradiction detected"
    end
  end

  @spec contradiction_type_description(atom() | nil) :: String.t()
  defp contradiction_type_description(:implication_contradiction),
    do: "Implication chain contradiction"

  defp contradiction_type_description(:direct_contradiction),
    do: "Direct contradiction between claims"

  defp contradiction_type_description(_), do: "General logical contradiction"

  @spec sanitize_id(String.t() | nil) :: String.t()
  defp sanitize_id(nil), do: "unknown"

  defp sanitize_id(id) when is_binary(id) do
    id
    |> String.replace(~r/[^a-zA-Z0-9_]/, "_")
    |> String.replace(~r/^[0-9]/, "c_\\0")
  end

  defp sanitize_id(id), do: sanitize_id(to_string(id))

  @spec balanced_delimiters?(String.t()) :: boolean()
  defp balanced_delimiters?(code) do
    parens = count_char(code, "(") == count_char(code, ")")
    brackets = count_char(code, "[") == count_char(code, "]")
    braces = count_char(code, "{") == count_char(code, "}")
    parens and brackets and braces
  end

  @spec count_char(String.t(), String.t()) :: non_neg_integer()
  defp count_char(string, char) do
    string
    |> String.graphemes()
    |> Enum.count(&(&1 == char))
  end
end

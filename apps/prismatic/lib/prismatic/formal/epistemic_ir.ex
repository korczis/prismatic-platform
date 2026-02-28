defmodule Prismatic.Formal.EpistemicIR do
  @moduledoc """
  EPISTEMIC INTERMEDIATE REPRESENTATION (IR)
  ==========================================

  Unified intermediate representation for Trinity Bridge formal verification chain.
  Provides common structure for claims, proofs, evidence, and confidence across
  KuzuDB (graph), Prolog (logic), and Lean4 (mathematical) verification systems.

  ## Architecture

  ```
  Claim/Hypothesis
       ↓
  Prolog inference (rychlá logika)
       ↓
  Kuzu graph consistency check
       ↓
  Lean4 formal verification (pokud threshold)
       ↓
  Epistemic Verdict
       ↓
  IR / PVM → další akce
  ```

  ## IR Structure

  All verification results are normalized into Epistemic IR format enabling:
  - Cross-system reasoning and validation
  - Confidence scoring and aggregation
  - Provenance tracking and audit trail
  - System-agnostic verdict generation
  """

  alias __MODULE__

  @enforce_keys [:id, :type, :status, :confidence, :provenance, :timestamp]
  defstruct [
    # Unique IR identifier
    :id,
    # :claim | :evidence | :proof | :verdict
    :type,
    # :pending | :validated | :refuted | :unknown
    :status,
    # Float 0.0-1.0
    :confidence,
    # IR content (varies by type)
    :content,
    # System that generated this IR
    :provenance,
    # Additional context data
    :context,
    # Other IR nodes this depends on
    :dependencies,
    # System-specific metadata
    :metadata,
    # Generation timestamp
    :timestamp,
    # IR schema version
    :version
  ]

  @type ir_type :: :claim | :evidence | :proof | :verdict
  @type ir_status :: :pending | :validated | :refuted | :unknown
  @type provenance :: :kuzu | :prolog | :lean4 | :trinity_bridge | :epistemic_engine

  @type t :: %__MODULE__{
          id: String.t(),
          type: ir_type(),
          status: ir_status(),
          confidence: float(),
          content: map(),
          provenance: provenance(),
          context: map(),
          dependencies: [String.t()],
          metadata: map(),
          timestamp: DateTime.t(),
          version: String.t()
        }

  @current_version "1.0.0"

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Creates new Epistemic IR node.

  ## Examples

      # Claim from user input
      {:ok, claim_ir} = EpistemicIR.new_claim("Person John works at CompanyX", %{
        person: "John",
        company: "CompanyX",
        relationship: "employment"
      })

      # Evidence from KuzuDB
      {:ok, evidence_ir} = EpistemicIR.new_evidence(%{
        graph_validation: true,
        nodes_valid: true,
        edges_valid: true
      }, :kuzu, %{confidence: 0.9})

      # Proof from Lean4
      {:ok, proof_ir} = EpistemicIR.new_proof(%{
        theorem: "employment_verification",
        proof_valid: true,
        mathematical_certainty: true
      }, :lean4, %{confidence: 1.0})
  """
  @spec new_claim(String.t(), map(), keyword()) :: {:ok, t()} | {:error, term()}
  def new_claim(claim_text, context \\ %{}, opts \\ []) do
    create_ir(
      :claim,
      %{
        claim_text: claim_text,
        logical_structure: extract_logical_structure(claim_text)
      },
      :epistemic_engine,
      context,
      opts
    )
  end

  @spec new_evidence(map(), provenance(), keyword()) :: {:ok, t()} | {:error, term()}
  def new_evidence(evidence_data, source, opts \\ []) do
    create_ir(:evidence, evidence_data, source, %{}, opts)
  end

  @spec new_proof(map(), provenance(), keyword()) :: {:ok, t()} | {:error, term()}
  def new_proof(proof_data, source, opts \\ []) do
    create_ir(:proof, proof_data, source, %{}, opts)
  end

  @spec new_verdict(map(), [String.t()], keyword()) :: {:ok, t()} | {:error, term()}
  def new_verdict(verdict_data, dependencies, opts \\ []) do
    opts_with_deps = Keyword.put(opts, :dependencies, dependencies)
    create_ir(:verdict, verdict_data, :trinity_bridge, %{}, opts_with_deps)
  end

  @doc """
  Converts Trinity Bridge verification result to Epistemic IR.

  ## Examples

      trinity_result = %{
        status: :success,
        kuzu_validation: %{nodes_valid: true, edges_valid: true},
        prolog_inference: %{inference_successful: true, solutions: [...]},
        lean4_proofs: %{proofs_generated: true, all_theorems_verified: true},
        confidence_score: 0.95
      }

      {:ok, ir_nodes} = EpistemicIR.from_trinity_result(trinity_result)
      # Returns list of IR nodes for each verification phase
  """
  @spec from_trinity_result(map()) :: {:ok, [t()]} | {:error, term()}
  def from_trinity_result(result) when is_map(result) do
    try do
      ir_nodes = []

      # Convert KuzuDB validation to IR
      ir_nodes =
        if Map.has_key?(result, :kuzu_validation) do
          {:ok, kuzu_ir} =
            new_evidence(result.kuzu_validation, :kuzu,
              confidence: calculate_kuzu_confidence(result.kuzu_validation)
            )

          [kuzu_ir | ir_nodes]
        else
          ir_nodes
        end

      # Convert Prolog inference to IR
      ir_nodes =
        if Map.has_key?(result, :prolog_inference) do
          {:ok, prolog_ir} =
            new_evidence(result.prolog_inference, :prolog,
              confidence: calculate_prolog_confidence(result.prolog_inference)
            )

          [prolog_ir | ir_nodes]
        else
          ir_nodes
        end

      # Convert Lean4 proofs to IR
      ir_nodes =
        if Map.has_key?(result, :lean4_proofs) do
          {:ok, lean4_ir} =
            new_proof(result.lean4_proofs, :lean4,
              confidence: calculate_lean4_confidence(result.lean4_proofs)
            )

          [lean4_ir | ir_nodes]
        else
          ir_nodes
        end

      # Create verdict IR from all evidence
      dependencies = Enum.map(ir_nodes, & &1.id)

      {:ok, verdict_ir} =
        new_verdict(
          %{
            overall_status: result.status,
            confidence_score: Map.get(result, :confidence_score, 0.0),
            synthesis: %{
              evidence_count: length(ir_nodes),
              verification_systems: [:kuzu, :prolog, :lean4]
            }
          },
          dependencies,
          confidence: Map.get(result, :confidence_score, 0.0)
        )

      {:ok, [verdict_ir | ir_nodes]}
    rescue
      error -> {:error, "Trinity result conversion failed: #{Exception.message(error)}"}
    end
  end

  @doc """
  Aggregates multiple IR nodes into single verdict with confidence scoring.
  """
  @spec aggregate_evidence([t()]) :: {:ok, t()} | {:error, term()}
  def aggregate_evidence(ir_nodes) when is_list(ir_nodes) do
    evidence_nodes = Enum.filter(ir_nodes, &(&1.type == :evidence))
    proof_nodes = Enum.filter(ir_nodes, &(&1.type == :proof))

    # Calculate aggregate confidence
    confidence = calculate_aggregate_confidence(evidence_nodes ++ proof_nodes)

    # Determine verdict status
    status = determine_verdict_status(evidence_nodes ++ proof_nodes, confidence)

    # Create verdict
    dependencies = Enum.map(ir_nodes, & &1.id)

    new_verdict(
      %{
        aggregate_confidence: confidence,
        evidence_summary: summarize_evidence(evidence_nodes),
        proof_summary: summarize_proofs(proof_nodes),
        recommendation: generate_recommendation(status, confidence)
      },
      dependencies,
      confidence: confidence,
      status: status
    )
  end

  @doc """
  Validates IR node structure and content.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%EpistemicIR{} = ir) do
    errors = []

    # Validate required fields
    errors = if is_nil(ir.id) or ir.id == "", do: ["ID required" | errors], else: errors
    errors = if is_nil(ir.type), do: ["Type required" | errors], else: errors
    errors = if is_nil(ir.confidence), do: ["Confidence required" | errors], else: errors

    # Validate confidence range
    errors =
      if ir.confidence < 0.0 or ir.confidence > 1.0 do
        ["Confidence must be 0.0-1.0" | errors]
      else
        errors
      end

    # Validate type-specific content
    errors =
      case ir.type do
        :claim -> validate_claim_content(ir.content, errors)
        :evidence -> validate_evidence_content(ir.content, errors)
        :proof -> validate_proof_content(ir.content, errors)
        :verdict -> validate_verdict_content(ir.content, errors)
      end

    if errors == [], do: :ok, else: {:error, errors}
  end

  @doc """
  Converts IR to various export formats.
  """
  @spec export(t(), :json | :markdown | :prolog | :lean4) :: {:ok, String.t()} | {:error, term()}
  def export(%EpistemicIR{} = ir, :json) do
    {:ok, Jason.encode!(ir, pretty: true)}
  end

  def export(%EpistemicIR{} = ir, :markdown) do
    markdown = """
    # Epistemic IR: #{ir.id}

    **Type**: #{ir.type}
    **Status**: #{ir.status}
    **Confidence**: #{ir.confidence}
    **Source**: #{ir.provenance}
    **Timestamp**: #{ir.timestamp}

    ## Content

    ```json
    #{Jason.encode!(ir.content, pretty: true)}
    ```

    ## Dependencies

    #{if ir.dependencies != [], do: "- " <> Enum.join(ir.dependencies, "\n- "), else: "_None_"}

    ## Metadata

    ```json
    #{Jason.encode!(ir.metadata, pretty: true)}
    ```
    """

    {:ok, markdown}
  end

  def export(%EpistemicIR{} = ir, :prolog) do
    prolog_fact = """
    epistemic_ir('#{ir.id}', #{ir.type}, #{ir.status}, #{ir.confidence}).
    provenance('#{ir.id}', #{ir.provenance}).
    timestamp('#{ir.id}', '#{ir.timestamp}').
    """

    {:ok, prolog_fact}
  end

  def export(%EpistemicIR{} = ir, :lean4) do
    lean4_def = """
    def #{sanitize_for_lean4(ir.id)} : EpistemicIR :=
    { id := "#{ir.id}",
      type := EpistemicType.#{ir.type},
      status := EpistemicStatus.#{ir.status},
      confidence := #{ir.confidence},
      provenance := ProvenanceSystem.#{ir.provenance} }
    """

    {:ok, lean4_def}
  end

  # ============================================================================
  # PRIVATE IMPLEMENTATION
  # ============================================================================

  defp create_ir(type, content, provenance, context, opts) do
    id = Keyword.get(opts, :id, generate_ir_id())
    confidence = Keyword.get(opts, :confidence, 0.5)
    status = Keyword.get(opts, :status, :pending)
    dependencies = Keyword.get(opts, :dependencies, [])
    metadata = Keyword.get(opts, :metadata, %{})

    ir = %EpistemicIR{
      id: id,
      type: type,
      status: status,
      confidence: confidence,
      content: content,
      provenance: provenance,
      context: context,
      dependencies: dependencies,
      metadata: metadata,
      timestamp: DateTime.utc_now(),
      version: @current_version
    }

    case validate(ir) do
      :ok -> {:ok, ir}
      {:error, errors} -> {:error, "IR validation failed: #{Enum.join(errors, ", ")}"}
    end
  end

  defp generate_ir_id do
    timestamp = System.system_time(:nanosecond)
    random = :rand.uniform(999_999)
    "ir_#{timestamp}_#{random}"
  end

  defp extract_logical_structure(claim_text) when is_binary(claim_text) do
    # Simple logical structure extraction
    # Production would use NLP or formal logic parsing
    %{
      predicates: extract_predicates(claim_text),
      entities: extract_entities(claim_text),
      relationships: extract_relationships(claim_text)
    }
  end

  defp extract_predicates(text) do
    # Simplified: look for action words
    predicates =
      ~r/\b(works|is|has|owns|manages|leads|reports|belongs)\b/i
      |> Regex.scan(text)
      |> Enum.map(fn [pred] -> String.downcase(pred) end)
      |> Enum.uniq()

    predicates
  end

  defp extract_entities(text) do
    # Simplified: look for capitalized words
    entities =
      ~r/\b[A-Z][a-zA-Z]+\b/
      |> Regex.scan(text)
      |> List.flatten()
      |> Enum.uniq()

    entities
  end

  defp extract_relationships(text) do
    # Simplified: look for relationship patterns
    cond do
      String.contains?(String.downcase(text), "works at") -> ["employment"]
      String.contains?(String.downcase(text), "owns") -> ["ownership"]
      String.contains?(String.downcase(text), "manages") -> ["management"]
      true -> ["unknown"]
    end
  end

  defp calculate_kuzu_confidence(kuzu_data) do
    valid_factors = [
      Map.get(kuzu_data, :nodes_valid),
      Map.get(kuzu_data, :edges_valid),
      Map.get(kuzu_data, :constraints_satisfied),
      Map.get(kuzu_data, :invariants_hold)
    ]

    valid_count = Enum.count(valid_factors, &(&1 == true))
    total_factors = length(valid_factors)

    if total_factors > 0, do: valid_count / total_factors, else: 0.0
  end

  defp calculate_prolog_confidence(prolog_data) do
    if Map.get(prolog_data, :inference_successful) do
      # Higher confidence for more solutions
      solution_count = length(Map.get(prolog_data, :solutions, []))
      base_confidence = 0.7
      bonus = min(solution_count * 0.05, 0.25)
      min(base_confidence + bonus, 1.0)
    else
      # Low but non-zero confidence for failed inference
      0.1
    end
  end

  defp calculate_lean4_confidence(lean4_data) do
    cond do
      # Mathematical proof = highest confidence
      Map.get(lean4_data, :all_theorems_verified) -> 1.0
      # Some proofs generated
      Map.get(lean4_data, :proofs_generated) -> 0.8
      # No proofs
      true -> 0.2
    end
  end

  defp calculate_aggregate_confidence(nodes) when is_list(nodes) do
    if nodes == [] do
      0.0
    else
      _confidences = Enum.map(nodes, & &1.confidence)
      # Weighted average with higher weight for proofs
      weighted_sum =
        Enum.reduce(nodes, 0.0, fn node, acc ->
          weight =
            case node.type do
              # Proofs get double weight
              :proof -> 2.0
              :evidence -> 1.0
              _ -> 0.5
            end

          acc + node.confidence * weight
        end)

      total_weight =
        Enum.reduce(nodes, 0.0, fn node, acc ->
          weight =
            case node.type do
              :proof -> 2.0
              :evidence -> 1.0
              _ -> 0.5
            end

          acc + weight
        end)

      weighted_sum / total_weight
    end
  end

  defp determine_verdict_status(_nodes, confidence) do
    cond do
      confidence >= 0.9 -> :validated
      confidence <= 0.3 -> :refuted
      # Needs more evidence
      confidence >= 0.6 -> :pending
      true -> :unknown
    end
  end

  defp summarize_evidence(evidence_nodes) do
    evidence_count = Enum.count(evidence_nodes)

    %{
      total_evidence: evidence_count,
      sources: Enum.map(evidence_nodes, & &1.provenance) |> Enum.uniq(),
      avg_confidence:
        if(evidence_nodes != [],
          do: Enum.sum(Enum.map(evidence_nodes, & &1.confidence)) / evidence_count,
          else: 0.0
        )
    }
  end

  defp summarize_proofs(proof_nodes) do
    %{
      total_proofs: length(proof_nodes),
      proof_sources: Enum.map(proof_nodes, & &1.provenance) |> Enum.uniq(),
      mathematical_certainty: Enum.any?(proof_nodes, &(&1.provenance == :lean4))
    }
  end

  defp generate_recommendation(status, confidence) do
    case {status, confidence} do
      {:validated, conf} when conf >= 0.9 ->
        "High confidence validation. Claim is well-supported."

      {:pending, conf} when conf >= 0.6 ->
        "Moderate confidence. Additional evidence recommended."

      {:refuted, conf} when conf <= 0.3 ->
        "Low confidence. Claim appears to be false."

      {:unknown, _} ->
        "Insufficient evidence for determination. More data needed."

      _ ->
        "Uncertain result. Manual review recommended."
    end
  end

  defp validate_claim_content(content, errors) do
    errors =
      if is_nil(Map.get(content, :claim_text)), do: ["Claim text required" | errors], else: errors

    errors =
      if is_nil(Map.get(content, :logical_structure)),
        do: ["Logical structure required" | errors],
        else: errors

    errors
  end

  defp validate_evidence_content(_content, errors), do: errors

  defp validate_proof_content(_content, errors), do: errors

  defp validate_verdict_content(content, errors) do
    if is_nil(Map.get(content, :recommendation)),
      do: ["Verdict recommendation required" | errors],
      else: errors
  end

  defp sanitize_for_lean4(string) do
    string
    |> String.replace(~r/[^a-zA-Z0-9_]/, "_")
    |> String.replace(~r/_+/, "_")
    |> String.trim("_")
  end

  # ============================================================================
  # CONVERSION FUNCTIONS (Required by VerdictSchema)
  # ============================================================================

  @doc """
  Converts an Autoevolve result to Epistemic IR evidence.
  """
  @spec from_autoevolve_result(map()) :: t()
  def from_autoevolve_result(result) when is_map(result) do
    %EpistemicIR{
      id: generate_ir_id(),
      type: :evidence,
      status: determine_status_from_result(result),
      confidence: Map.get(result, :confidence, 0.5),
      content: %{
        source_type: :autoevolve,
        data: result
      },
      provenance: :epistemic_engine,
      context: Map.get(result, :context, %{}),
      dependencies: [],
      metadata: Map.get(result, :metadata, %{}),
      timestamp: DateTime.utc_now(),
      version: @current_version
    }
  end

  @doc """
  Converts an OSINT result to Epistemic IR evidence.
  """
  @spec from_osint_result(map()) :: t()
  def from_osint_result(result) when is_map(result) do
    %EpistemicIR{
      id: generate_ir_id(),
      type: :evidence,
      status: determine_status_from_result(result),
      confidence: Map.get(result, :confidence, 0.5),
      content: %{
        source_type: :osint,
        data: result
      },
      provenance: :epistemic_engine,
      context: Map.get(result, :context, %{}),
      dependencies: [],
      metadata: Map.get(result, :metadata, %{}),
      timestamp: DateTime.utc_now(),
      version: @current_version
    }
  end

  @doc """
  Converts a UI interaction result to Epistemic IR evidence.
  """
  @spec from_ui_result(map()) :: t()
  def from_ui_result(result) when is_map(result) do
    %EpistemicIR{
      id: generate_ir_id(),
      type: :evidence,
      status: determine_status_from_result(result),
      confidence: Map.get(result, :confidence, 0.5),
      content: %{
        source_type: :ui_interaction,
        data: result
      },
      provenance: :epistemic_engine,
      context: Map.get(result, :context, %{}),
      dependencies: [],
      metadata: Map.get(result, :metadata, %{}),
      timestamp: DateTime.utc_now(),
      version: @current_version
    }
  end

  @doc """
  Converts an LLM reasoning result to Epistemic IR evidence.
  """
  @spec from_llm_result(map()) :: t()
  def from_llm_result(result) when is_map(result) do
    %EpistemicIR{
      id: generate_ir_id(),
      type: :evidence,
      status: determine_status_from_result(result),
      confidence: Map.get(result, :confidence, 0.5),
      content: %{
        source_type: :llm_reasoning,
        data: result
      },
      provenance: :epistemic_engine,
      context: Map.get(result, :context, %{}),
      dependencies: [],
      metadata: Map.get(result, :metadata, %{}),
      timestamp: DateTime.utc_now(),
      version: @current_version
    }
  end

  @doc """
  Converts an Epistemic IR struct to a map for serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%EpistemicIR{} = ir) do
    %{
      id: ir.id,
      type: ir.type,
      status: ir.status,
      confidence: ir.confidence,
      content: ir.content,
      provenance: ir.provenance,
      context: ir.context,
      dependencies: ir.dependencies,
      metadata: ir.metadata,
      timestamp: ir.timestamp && DateTime.to_iso8601(ir.timestamp),
      version: ir.version
    }
  end

  @doc """
  Creates an Epistemic IR struct from a map.
  """
  @spec from_map(map()) :: t()
  def from_map(map) when is_map(map) do
    %EpistemicIR{
      id: Map.get(map, :id) || Map.get(map, "id"),
      type: parse_atom(Map.get(map, :type) || Map.get(map, "type")),
      status: parse_atom(Map.get(map, :status) || Map.get(map, "status")),
      confidence: Map.get(map, :confidence) || Map.get(map, "confidence") || 0.5,
      content: Map.get(map, :content) || Map.get(map, "content") || %{},
      provenance: parse_atom(Map.get(map, :provenance) || Map.get(map, "provenance")),
      context: Map.get(map, :context) || Map.get(map, "context") || %{},
      dependencies: Map.get(map, :dependencies) || Map.get(map, "dependencies") || [],
      metadata: Map.get(map, :metadata) || Map.get(map, "metadata") || %{},
      timestamp: parse_timestamp(Map.get(map, :timestamp) || Map.get(map, "timestamp")),
      version: Map.get(map, :version) || Map.get(map, "version") || @current_version
    }
  end

  defp determine_status_from_result(result) do
    case Map.get(result, :status) do
      :success -> :validated
      :failure -> :refuted
      :pending -> :pending
      _ -> :unknown
    end
  end

  defp parse_atom(nil), do: nil
  defp parse_atom(atom) when is_atom(atom), do: atom
  defp parse_atom(string) when is_binary(string), do: String.to_existing_atom(string)

  defp parse_timestamp(nil), do: DateTime.utc_now()
  defp parse_timestamp(%DateTime{} = dt), do: dt

  defp parse_timestamp(string) when is_binary(string) do
    case DateTime.from_iso8601(string) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now()
    end
  end
end

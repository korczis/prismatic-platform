defmodule PrismaticCer.Intelligence.EvidenceNode do
  @moduledoc """
  Evidence Node structure for Epistemic Intelligence Engine.

  Represents a single piece of evidence in the epistemic reasoning graph.
  Each node contains:
  - Source identification and type
  - Confidence level (0.0-1.0)
  - Evidence weight for risk calculation
  - Human-readable reasoning explanation
  - Dependencies on other evidence nodes

  This is a core component of Prismatic's unique interpretability framework,
  enabling transparent, auditable decision-making that competitors cannot replicate.

  ## Example

      evidence_node = %EvidenceNode{
        id: "isir_check_001",
        source: :isir,
        evidence_type: :insolvency_check,
        finding_type: :insolvency,
        severity: :warning,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "ISIR search found 1 concluded insolvency proceeding from 2020",
        raw_data: %{case_number: "KSBR 28 INS 12345/2020", status: "concluded"},
        dependencies: [],
        timestamp: ~U[2025-12-01 09:30:00Z]
      }
  """

  @type t :: %__MODULE__{
          id: String.t(),
          source: atom(),
          evidence_type: atom(),
          finding_type: atom() | nil,
          severity: :info | :warning | :critical | nil,
          confidence: float(),
          weight: float(),
          reasoning: String.t(),
          raw_data: map(),
          dependencies: [String.t()],
          timestamp: DateTime.t(),
          metadata: map()
        }

  defstruct [
    :id,
    :source,
    :evidence_type,
    :finding_type,
    :severity,
    :confidence,
    :weight,
    :reasoning,
    :raw_data,
    :dependencies,
    :timestamp,
    :metadata
  ]

  @finding_to_evidence_type %{
    insolvency: :insolvency_check,
    court_case: :court_record_search,
    execution: :execution_search,
    breach_exposure: :breach_database_check,
    dark_web_exposure: :dark_web_monitoring,
    company_affiliation_risk: :company_affiliation_analysis,
    supplier_verification_risk: :supplier_verification,
    outsourcing_risk: :outsourcing_pattern_detection
  }

  @doc """
  Creates a new evidence node with auto-generated ID and timestamp.

  ## Parameters

  - `attrs` - Map of attributes:
    - `:source` (required) - Data source atom (e.g., :isir, :ares, :osint_breach)
    - `:evidence_type` (required) - Type of evidence (e.g., :insolvency_check, :company_verification)
    - `:confidence` (required) - Confidence level 0.0-1.0
    - `:weight` (required) - Evidence weight for scoring
    - `:reasoning` (required) - Human-readable explanation
    - `:finding_type` (optional) - Associated finding type
    - `:severity` (optional) - Severity level
    - `:raw_data` (optional) - Raw evidence data
    - `:dependencies` (optional) - List of dependent node IDs

  ## Returns

  `{:ok, %EvidenceNode{}}` or `{:error, reason}`

  ## Example

      {:ok, node} = EvidenceNode.new(%{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "No insolvency proceedings found"
      })
  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(attrs) when is_map(attrs) do
    with {:ok, source} <- validate_required(attrs, :source),
         {:ok, evidence_type} <- validate_required(attrs, :evidence_type),
         {:ok, confidence} <- validate_confidence(Map.get(attrs, :confidence)),
         {:ok, weight} <- validate_weight(Map.get(attrs, :weight)),
         {:ok, reasoning} <- validate_reasoning(Map.get(attrs, :reasoning)) do
      node = %__MODULE__{
        id: generate_node_id(source, evidence_type),
        source: source,
        evidence_type: evidence_type,
        finding_type: Map.get(attrs, :finding_type),
        severity: Map.get(attrs, :severity),
        confidence: confidence,
        weight: weight,
        reasoning: reasoning,
        raw_data: Map.get(attrs, :raw_data, %{}),
        dependencies: Map.get(attrs, :dependencies, []),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: Map.get(attrs, :metadata, %{})
      }

      {:ok, node}
    else
      {:error, _reason} = error -> error
      error -> {:error, {:validation_failed, error}}
    end
  end

  def new(_), do: {:error, :invalid_attributes}

  @doc """
  Creates an evidence node from a screening finding.

  Automatically extracts confidence and weight based on finding source and severity.

  ## Parameters

  - `finding` - A screening finding map with :source, :type, :severity, etc.
  - `reasoning` - Human-readable explanation for this evidence

  ## Returns

  `{:ok, %EvidenceNode{}}` or `{:error, reason}`
  """
  @spec from_finding(map(), String.t()) :: {:ok, t()} | {:error, term()}
  def from_finding(finding, reasoning) when is_map(finding) and is_binary(reasoning) do
    source = Map.get(finding, :source)
    finding_type = Map.get(finding, :type)
    confidence = calculate_source_confidence(source)
    weight = calculate_finding_weight(finding)

    new(%{
      source: source,
      evidence_type: finding_to_evidence_type(finding_type),
      finding_type: finding_type,
      severity: Map.get(finding, :severity),
      confidence: confidence,
      weight: weight,
      reasoning: reasoning,
      raw_data: Map.get(finding, :data, %{}),
      dependencies: []
    })
  end

  def from_finding(_, _), do: {:error, :invalid_finding}

  @doc """
  Calculates the effective contribution of this evidence node to the final score.

  Effective contribution = weight × confidence

  ## Returns

  Float representing the weighted contribution (0.0-1.0)
  """
  @spec effective_contribution(t()) :: float()
  def effective_contribution(%__MODULE__{weight: weight, confidence: confidence}) do
    Float.round(weight * confidence, 4)
  end

  @doc """
  Formats the evidence node for human-readable display.

  ## Returns

  String with formatted evidence description
  """
  @spec format_display(t()) :: String.t()
  def format_display(%__MODULE__{} = node) do
    severity_icon = severity_to_icon(node.severity)
    confidence_bar = confidence_to_bar(node.confidence)

    """
    #{severity_icon} [#{node.source}] #{node.evidence_type}
       Confidence: #{confidence_bar} #{Float.round(node.confidence * 100, 1)}%
       Weight: #{Float.round(node.weight, 2)}
       Reasoning: #{node.reasoning}
    """
  end

  @doc """
  Converts evidence node to a map suitable for JSON serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = node) do
    %{
      id: node.id,
      source: Atom.to_string(node.source),
      evidence_type: Atom.to_string(node.evidence_type),
      finding_type: node.finding_type && Atom.to_string(node.finding_type),
      severity: node.severity && Atom.to_string(node.severity),
      confidence: node.confidence,
      weight: node.weight,
      reasoning: node.reasoning,
      raw_data: node.raw_data,
      dependencies: node.dependencies,
      timestamp: DateTime.to_iso8601(node.timestamp),
      effective_contribution: effective_contribution(node)
    }
  end

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp validate_required(attrs, key) do
    case Map.get(attrs, key) do
      nil -> {:error, {:missing_required, key}}
      value -> {:ok, value}
    end
  end

  defp validate_confidence(nil), do: {:error, :confidence_required}

  defp validate_confidence(confidence) when is_number(confidence) do
    cond do
      confidence < 0.0 -> {:error, :confidence_below_zero}
      confidence > 1.0 -> {:error, :confidence_above_one}
      true -> {:ok, confidence / 1.0}
    end
  end

  defp validate_confidence(_), do: {:error, :invalid_confidence}

  defp validate_weight(nil), do: {:error, :weight_required}

  defp validate_weight(weight) when is_number(weight) do
    cond do
      weight < 0.0 -> {:error, :weight_below_zero}
      weight > 1.0 -> {:error, :weight_above_one}
      true -> {:ok, weight / 1.0}
    end
  end

  defp validate_weight(_), do: {:error, :invalid_weight}

  defp validate_reasoning(nil), do: {:error, :reasoning_required}
  defp validate_reasoning(""), do: {:error, :reasoning_empty}
  defp validate_reasoning(reasoning) when is_binary(reasoning), do: {:ok, reasoning}
  defp validate_reasoning(_), do: {:error, :invalid_reasoning}

  # ============================================================================
  # Private Functions - ID Generation
  # ============================================================================

  defp generate_node_id(source, evidence_type) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)
    random = :rand.uniform(9999) |> Integer.to_string() |> String.pad_leading(4, "0")
    "#{source}_#{evidence_type}_#{timestamp}_#{random}"
  end

  # ============================================================================
  # Private Functions - Confidence Calculation
  # ============================================================================

  @doc false
  def calculate_source_confidence(source) do
    # Source confidence based on data source reliability
    case source do
      # Official Czech registries - highest confidence
      :isir -> 0.95
      :ares -> 0.95
      :court_cases -> 0.92
      :executors -> 0.90
      :commercial_register -> 0.95
      # OSINT sources - variable confidence
      :osint_breach -> 0.85
      :osint_dark_web -> 0.70
      :osint_email -> 0.80
      :osint_social -> 0.65
      :osint_password -> 0.75
      :osint_account_correlation -> 0.72
      :osint_legal -> 0.85
      :osint_economic -> 0.80
      :osint_connections -> 0.75
      :osint_media -> 0.70
      # Supplier risk sources
      :osint_supplier_risk -> 0.78
      :osint_company_affiliation -> 0.82
      :osint_outsourcing_risk -> 0.70
      # Default for unknown sources
      _ -> 0.50
    end
  end

  defp calculate_finding_weight(finding) do
    base_weight = finding_type_base_weight(Map.get(finding, :type))

    severity_multiplier =
      case Map.get(finding, :severity) do
        :critical -> 1.0
        :warning -> 0.7
        :info -> 0.3
        _ -> 0.5
      end

    Float.round(base_weight * severity_multiplier, 3)
  end

  defp finding_type_base_weight(type) do
    case type do
      # Czech registry findings
      :insolvency -> 0.40
      :court_case -> 0.30
      :execution -> 0.35
      :company_connection -> 0.10
      # Digital profile findings
      :breach_exposure -> 0.25
      :dark_web_exposure -> 0.30
      :email_risk -> 0.20
      :social_profile -> 0.05
      # Technical security findings
      :weak_password_exposure -> 0.35
      :password_reuse -> 0.30
      :account_compromise -> 0.25
      :repeated_compromise -> 0.40
      :sensitive_data_exposure -> 0.45
      # Legal/economic findings
      :insolvency_exposure -> 0.40
      :court_case_exposure -> 0.30
      :execution_exposure -> 0.35
      :risky_entity_connection -> 0.25
      :negative_media_exposure -> 0.20
      # Supplier risk findings (NEW)
      :company_affiliation_risk -> 0.30
      :supplier_verification_risk -> 0.35
      :outsourcing_risk -> 0.25
      :personnel_outsourcing_pattern -> 0.30
      # Default
      _ -> 0.15
    end
  end

  defp finding_to_evidence_type(type) do
    Map.get(@finding_to_evidence_type, type, type)
  end

  # ============================================================================
  # Private Functions - Display Formatting
  # ============================================================================

  defp severity_to_icon(:critical), do: "🔴"
  defp severity_to_icon(:warning), do: "🟡"
  defp severity_to_icon(:info), do: "🟢"
  defp severity_to_icon(_), do: "⚪"

  defp confidence_to_bar(confidence) do
    filled = round(confidence * 10)
    empty = 10 - filled
    String.duplicate("█", filled) <> String.duplicate("░", empty)
  end
end

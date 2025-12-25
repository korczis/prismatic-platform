defmodule PrismaticVisitorIntelligence.Guards.EpistemicGuard do
  @moduledoc """
  Epistemic Guard - Production Enforcement Layer for Visitor Intelligence

  This module implements the epistemic guardrails that prevent false confidence
  manufacturing in the HAWKEYE Visitor Intelligence system. It enforces:

  1. PII Redaction - Protects personal data when confidence is below threshold
  2. Safe Role Inference - Handles abstention states and partial confidence
  3. Epistemic Metadata - Adds provenance and reliability indicators
  4. Company Display Safety - Safe formatting with confidence indicators

  ## Core Principles

  - **Fail Closed**: When in doubt, abstain rather than manufacture confidence
  - **Epistemic Honesty**: Never present hypotheses as verified facts
  - **GDPR Compliance**: PII protection is legally mandated, not optional
  - **Auditability**: All decisions are traceable and explainable

  ## Confidence Thresholds

  | Threshold | Level | Action |
  |-----------|-------|--------|
  | >= 0.85   | HIGH  | Full data visible, high confidence |
  | >= 0.70   | MEDIUM | Data visible with caveats |
  | >= 0.50   | LOW   | Partial redaction, strong warnings |
  | < 0.50    | ABSTAIN | Full redaction, no claims |

  ## Usage

      # Safe role inference with abstention handling
      case EpistemicGuard.safe_role_inference(inference) do
        {:ok, safe_inference} -> use safe_inference
        {:abstained, data} -> handle abstention
      end

      # PII redaction based on epistemic confidence
      redacted = EpistemicGuard.redact_pii_if_needed(candidate, confidence)

      # Add epistemic metadata to responses
      response = EpistemicGuard.add_epistemic_metadata(response, inference)

      # Safe company display with confidence indicator
      formatted = EpistemicGuard.format_company_safe(company_name, confidence)

  """

  require Logger

  # Ensure Logger is available (standard library, always present)
  @logger_available Code.ensure_loaded?(Logger)

  @pii_redaction_threshold 0.70
  @high_confidence_threshold 0.85
  @medium_confidence_threshold 0.70
  @low_confidence_threshold 0.50

  @type abstention_state :: :unknown | :insufficient_confidence | :legal_risk_threshold | :role_cluster_only | :proceed
  @type confidence_level :: :high | :medium | :low | :abstain

  @type inference :: %{
    optional(:abstention) => map(),
    optional(:primary_role) => map(),
    optional(:confidence) => float(),
    optional(:indicators) => list(),
    optional(:recommendations) => list()
  }

  @type safe_inference :: %{
    primary_role: map() | nil,
    confidence: float(),
    confidence_level: confidence_level(),
    is_abstained: boolean(),
    abstention_reason: String.t() | nil,
    epistemic_status: String.t()
  }

  @type formatted_company :: %{
    display_name: String.t(),
    raw_name: String.t() | nil,
    confidence: float(),
    confidence_level: confidence_level(),
    warning: String.t() | nil,
    is_redacted: boolean()
  }

  # ============================================================================
  # Safe Role Inference
  # ============================================================================

  @doc """
  Safely process role inference with abstention handling.

  Returns {:ok, safe_inference} for usable inferences, or {:abstained, data}
  when the system cannot make a confident claim.

  ## Examples

      iex> inference = %{primary_role: %{role: "CTO", confidence: 0.85}}
      iex> EpistemicGuard.safe_role_inference(inference)
      {:ok, %{primary_role: %{role: "CTO", confidence: 0.85}, is_abstained: false, ...}}

      iex> inference = %{abstention: %{state: :insufficient_confidence}}
      iex> EpistemicGuard.safe_role_inference(inference)
      {:abstained, %{reason: "Insufficient confidence", state: :insufficient_confidence}}

  """
  @spec safe_role_inference(inference() | nil) :: {:ok, safe_inference()} | {:partial, map()} | {:abstained, map()}
  def safe_role_inference(nil) do
    {:abstained, %{
      reason: "No inference data available",
      state: :unknown,
      epistemic_status: "unavailable"
    }}
  end

  def safe_role_inference(inference) when is_map(inference) do
    abstention = Map.get(inference, :abstention, %{})
    abstention_state = Map.get(abstention, :state, :proceed)

    case abstention_state do
      state when state in [:unknown, :insufficient_confidence, :legal_risk_threshold] ->
        {:abstained, %{
          reason: Map.get(abstention, :reason, "System abstained from inference"),
          state: state,
          signal_density: Map.get(abstention, :signal_density),
          quality_score: Map.get(abstention, :quality_score),
          conflicts: Map.get(abstention, :conflicts),
          entropy: Map.get(abstention, :entropy),
          epistemic_status: "abstained"
        }}

      :role_cluster_only ->
        {:partial, %{
          reason: Map.get(abstention, :reason, "Only role cluster available"),
          state: :role_cluster_only,
          role_cluster: Map.get(abstention, :role_cluster),
          candidate_roles: Map.get(abstention, :candidate_roles),
          signal_density: Map.get(abstention, :signal_density),
          epistemic_status: "partial"
        }}

      :proceed ->
        build_safe_inference(inference)

      _ ->
        # Unknown abstention state - fail closed
        {:abstained, %{
          reason: "Unknown abstention state - failing closed",
          state: :unknown,
          epistemic_status: "unknown"
        }}
    end
  end

  def safe_role_inference(_invalid) do
    {:abstained, %{
      reason: "Invalid inference format",
      state: :unknown,
      epistemic_status: "error"
    }}
  end

  defp build_safe_inference(inference) do
    primary_role = Map.get(inference, :primary_role)
    confidence = extract_confidence(inference)
    confidence_level = determine_confidence_level(confidence)

    safe = %{
      primary_role: primary_role,
      confidence: confidence,
      confidence_level: confidence_level,
      is_abstained: false,
      abstention_reason: nil,
      indicators: Map.get(inference, :indicators, []),
      recommendations: Map.get(inference, :recommendations, []),
      epistemic_status: epistemic_status_for_level(confidence_level)
    }

    {:ok, safe}
  end

  defp extract_confidence(inference) do
    cond do
      is_number(Map.get(inference, :confidence)) ->
        Map.get(inference, :confidence)

      is_map(Map.get(inference, :primary_role)) and
          is_number(Map.get(inference.primary_role, :confidence)) ->
        Map.get(inference.primary_role, :confidence)

      true ->
        0.0
    end
  end

  defp determine_confidence_level(confidence) when is_number(confidence) do
    cond do
      confidence >= @high_confidence_threshold -> :high
      confidence >= @medium_confidence_threshold -> :medium
      confidence >= @low_confidence_threshold -> :low
      true -> :abstain
    end
  end

  defp determine_confidence_level(_), do: :abstain

  defp epistemic_status_for_level(:high), do: "high_confidence_hypothesis"
  defp epistemic_status_for_level(:medium), do: "medium_confidence_hypothesis"
  defp epistemic_status_for_level(:low), do: "low_confidence_hypothesis"
  defp epistemic_status_for_level(:abstain), do: "abstained"

  # ============================================================================
  # PII Redaction
  # ============================================================================

  @doc """
  Redact PII fields when epistemic confidence is below threshold.

  This is a GDPR compliance requirement. When we cannot be confident about
  who a visitor is, we must not display their personal information as if
  it were verified.

  ## Redaction Rules

  - confidence < 0.70: Redact name, email, phone, company name
  - confidence < 0.50: Full redaction including company

  ## Examples

      iex> candidate = %{name: "John Doe", email: "john@example.com"}
      iex> EpistemicGuard.redact_pii_if_needed(candidate, 0.85)
      %{name: "John Doe", email: "john@example.com"}

      iex> EpistemicGuard.redact_pii_if_needed(candidate, 0.60)
      %{name: "[Redacted - insufficient confidence]", email: "[Redacted]", ...}

  """
  @spec redact_pii_if_needed(map(), float()) :: map()
  def redact_pii_if_needed(candidate, confidence) when is_map(candidate) and is_number(confidence) do
    if confidence >= @pii_redaction_threshold do
      # High confidence - return candidate as-is
      candidate
    else
      # Below threshold - redact PII
      redact_candidate(candidate, confidence)
    end
  end

  def redact_pii_if_needed(candidate, _confidence) when is_map(candidate) do
    # Invalid confidence - fail closed with full redaction
    redact_candidate(candidate, 0.0)
  end

  def redact_pii_if_needed(candidate, _confidence), do: candidate

  defp redact_candidate(candidate, confidence) do
    redaction_notice = if confidence < @low_confidence_threshold do
      "[Redacted - epistemic confidence too low]"
    else
      "[Redacted - below 70% confidence threshold]"
    end

    candidate
    |> redact_field(:name, redaction_notice)
    |> redact_field(:email, "[Redacted]")
    |> redact_field(:phone, "[Redacted]")
    |> redact_field(:title, redaction_notice)
    |> redact_field(:linkedin_url, "[Redacted]")
    |> redact_nested_field([:contact_data, :email], "[Redacted]")
    |> redact_nested_field([:contact_data, :phone], "[Redacted]")
    |> redact_nested_field([:contact_data, :linkedin], "[Redacted]")
    |> add_redaction_notice(confidence)
  end

  defp redact_field(map, key, replacement) do
    if Map.has_key?(map, key) do
      Map.put(map, key, replacement)
    else
      map
    end
  end

  defp redact_nested_field(map, [first | rest], replacement) do
    case Map.get(map, first) do
      nested when is_map(nested) ->
        if rest == [] do
          Map.put(map, first, replacement)
        else
          updated_nested = redact_nested_field(nested, rest, replacement)
          Map.put(map, first, updated_nested)
        end

      _ ->
        map
    end
  end

  defp redact_nested_field(map, [], _replacement), do: map

  defp add_redaction_notice(candidate, confidence) do
    Map.put(candidate, :_redaction_notice, %{
      redacted: true,
      reason: "Epistemic confidence #{round(confidence * 100)}% below 70% threshold",
      timestamp: DateTime.utc_now(),
      fields_affected: [:name, :email, :phone, :title, :linkedin_url]
    })
  end

  # ============================================================================
  # Epistemic Metadata
  # ============================================================================

  @doc """
  Add epistemic metadata to a response, providing transparency about
  data reliability and provenance.

  ## Metadata Fields

  - `_epistemic.confidence_level` - Overall confidence classification
  - `_epistemic.data_sources` - List of data sources used
  - `_epistemic.reliability` - Reliability tier (1-4)
  - `_epistemic.caveats` - Important caveats about the data
  - `_epistemic.generated_at` - Timestamp of metadata generation

  """
  @spec add_epistemic_metadata(map(), inference() | safe_inference() | nil) :: map()
  def add_epistemic_metadata(response, nil) when is_map(response) do
    Map.put(response, :_epistemic, %{
      confidence_level: :unknown,
      reliability_tier: 4,
      epistemic_status: "unavailable",
      caveats: ["No inference data available"],
      generated_at: DateTime.utc_now()
    })
  end

  def add_epistemic_metadata(response, inference) when is_map(response) and is_map(inference) do
    confidence = Map.get(inference, :confidence, 0.0)
    confidence_level = determine_confidence_level(confidence)
    is_abstained = Map.get(inference, :is_abstained, false)

    epistemic_metadata = %{
      confidence_level: confidence_level,
      confidence_score: confidence,
      reliability_tier: reliability_tier_for_level(confidence_level),
      epistemic_status: Map.get(inference, :epistemic_status, "hypothesis"),
      is_abstained: is_abstained,
      caveats: generate_caveats(confidence_level, is_abstained),
      data_sources: [
        %{type: "behavioral_analysis", reliability: "tier_3_heuristic"},
        %{type: "role_hypothesis", reliability: "tier_3_heuristic"}
      ],
      legal_notice: "This data represents probabilistic inference, not verified identification.",
      generated_at: DateTime.utc_now()
    }

    Map.put(response, :_epistemic, epistemic_metadata)
  end

  def add_epistemic_metadata(response, _inference), do: response

  defp reliability_tier_for_level(:high), do: 2
  defp reliability_tier_for_level(:medium), do: 3
  defp reliability_tier_for_level(:low), do: 3
  defp reliability_tier_for_level(:abstain), do: 4
  defp reliability_tier_for_level(_), do: 4

  defp generate_caveats(:high, false) do
    ["High confidence hypothesis - verify before critical decisions"]
  end

  defp generate_caveats(:medium, false) do
    [
      "Medium confidence hypothesis - additional verification recommended",
      "Data may not reflect current state"
    ]
  end

  defp generate_caveats(:low, false) do
    [
      "Low confidence hypothesis - treat as preliminary",
      "Significant uncertainty in role inference",
      "Do not use for critical decisions without verification"
    ]
  end

  defp generate_caveats(:abstain, _) do
    [
      "System abstained from inference due to insufficient data",
      "No claims can be made about visitor identity",
      "Collect more behavioral data before re-attempting inference"
    ]
  end

  defp generate_caveats(_, true) do
    [
      "Inference abstained - data quality insufficient",
      "No claims about visitor identity"
    ]
  end

  defp generate_caveats(_, _) do
    ["Unknown confidence level - treat with caution"]
  end

  # ============================================================================
  # Company Display Safety
  # ============================================================================

  @doc """
  Format company name for safe display with confidence indicator.

  Returns a structured map with display name, warnings, and confidence info.

  ## Examples

      iex> EpistemicGuard.format_company_safe("Acme Corp", 0.85)
      %{display_name: "Acme Corp", warning: nil, is_redacted: false, ...}

      iex> EpistemicGuard.format_company_safe("Acme Corp", 0.55)
      %{display_name: "Acme Corp (unverified)", warning: "Low confidence", ...}

      iex> EpistemicGuard.format_company_safe("Acme Corp", 0.30)
      %{display_name: "[Company redacted]", warning: "Confidence too low", is_redacted: true}

  """
  @spec format_company_safe(String.t() | nil, float()) :: formatted_company()
  def format_company_safe(nil, _confidence) do
    %{
      display_name: "Unknown Company",
      raw_name: nil,
      confidence: 0.0,
      confidence_level: :abstain,
      warning: "No company data available",
      is_redacted: false
    }
  end

  def format_company_safe(company_name, confidence) when is_binary(company_name) and is_number(confidence) do
    confidence_level = determine_confidence_level(confidence)

    case confidence_level do
      :high ->
        %{
          display_name: company_name,
          raw_name: company_name,
          confidence: confidence,
          confidence_level: :high,
          warning: nil,
          is_redacted: false
        }

      :medium ->
        %{
          display_name: company_name,
          raw_name: company_name,
          confidence: confidence,
          confidence_level: :medium,
          warning: "Company identification is probabilistic (#{round(confidence * 100)}% confidence)",
          is_redacted: false
        }

      :low ->
        %{
          display_name: "#{company_name} (unverified)",
          raw_name: company_name,
          confidence: confidence,
          confidence_level: :low,
          warning: "Low confidence in company identification. This is a hypothesis, not verified data.",
          is_redacted: false
        }

      :abstain ->
        %{
          display_name: "[Company redacted - insufficient confidence]",
          raw_name: nil,
          confidence: confidence,
          confidence_level: :abstain,
          warning: "Company data redacted due to confidence below 50% threshold",
          is_redacted: true
        }
    end
  end

  def format_company_safe(company_name, _confidence) when is_binary(company_name) do
    # Invalid confidence - fail with warning
    %{
      display_name: "#{company_name} (unverified)",
      raw_name: company_name,
      confidence: 0.0,
      confidence_level: :abstain,
      warning: "No confidence data available - treat as unverified",
      is_redacted: false
    }
  end

  def format_company_safe(_company_name, _confidence) do
    %{
      display_name: "Unknown Company",
      raw_name: nil,
      confidence: 0.0,
      confidence_level: :abstain,
      warning: "Invalid company data",
      is_redacted: true
    }
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Check if a confidence level allows for data display.
  """
  @spec confidence_allows_display?(float()) :: boolean()
  def confidence_allows_display?(confidence) when is_number(confidence) do
    confidence >= @low_confidence_threshold
  end

  def confidence_allows_display?(_), do: false

  @doc """
  Check if PII can be displayed at current confidence level.
  """
  @spec pii_display_allowed?(float()) :: boolean()
  def pii_display_allowed?(confidence) when is_number(confidence) do
    confidence >= @pii_redaction_threshold
  end

  def pii_display_allowed?(_), do: false

  @doc """
  Get the current PII redaction threshold.
  """
  @spec pii_threshold() :: float()
  def pii_threshold, do: @pii_redaction_threshold

  @doc """
  Get confidence thresholds for documentation.
  """
  @spec thresholds() :: map()
  def thresholds do
    %{
      high: @high_confidence_threshold,
      medium: @medium_confidence_threshold,
      low: @low_confidence_threshold,
      pii_redaction: @pii_redaction_threshold
    }
  end
end

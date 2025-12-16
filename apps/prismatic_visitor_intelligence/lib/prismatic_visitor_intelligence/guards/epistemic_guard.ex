defmodule PrismaticVisitorIntelligence.Guards.EpistemicGuard do
  @moduledoc """
  Epistemic consistency enforcement layer for HAWKEYE system.

  Provides guardrails for confidence-based PII redaction and abstention enforcement.
  ALL modules accessing role_inference or candidate PII MUST use this guard.

  ## Invariants Enforced

  1. PII Redaction: confidence < 0.70 → redact name/email/title
  2. Abstention Enforcement: abstention.state != :proceed → no role exposure
  3. Company Confidence: confidence < 0.50 → display with warning
  4. Epistemic Metadata: all responses include _epistemic field

  ## P0 Production Hardening (2025-12-16)

  Created to prevent epistemic consistency violations discovered in audit.
  """

  @pii_confidence_threshold 0.70
  @company_confidence_threshold 0.50

  @doc """
  Safely access role inference with abstention check.

  Returns:
  - {:ok, inference} if abstention.state == :proceed
  - {:partial, data} if abstention.state == :role_cluster_only
  - {:abstained, reason} for hard abstention states

  ## Examples

      iex> safe_role_inference(%{abstention: %{state: :proceed}, primary_role: ...})
      {:ok, %{...}}

      iex> safe_role_inference(%{abstention: %{state: :insufficient_confidence, reason: "low signal"}})
      {:abstained, %{reason: "low signal", ...}}
  """
  def safe_role_inference(%{abstention: abstention} = inference) do
    case abstention.state do
      :proceed ->
        {:ok, inference}

      :role_cluster_only ->
        {:partial,
         %{
           role_cluster: abstention.role_cluster,
           confidence: inference.confidence_level,
           note: "Cluster-level inference only. Specific role unavailable."
         }}

      state when state in [:unknown, :insufficient_confidence, :legal_risk] ->
        {:abstained,
         %{
           reason: abstention.reason,
           state: state,
           note: "Insufficient data quality for role inference. System abstained."
         }}
    end
  end

  @doc """
  Redact PII fields based on confidence threshold.

  If confidence < 0.70, replaces:
  - name → "[REDACTED - LOW CONFIDENCE]"
  - email → "[HYPOTHESIS ONLY]"
  - title → "[INFERRED - UNVALIDATED]"

  ## Examples

      iex> redact_pii_if_needed(%{name: "John Doe", email: "john@example.com"}, 0.6)
      %{name: "[REDACTED - CONFIDENCE 60%]", email: "[HYPOTHESIS ONLY]", ...}

      iex> redact_pii_if_needed(%{name: "Jane Smith"}, 0.8)
      %{name: "Jane Smith"}
  """
  def redact_pii_if_needed(candidate, confidence) when is_number(confidence) do
    if confidence < @pii_confidence_threshold do
      candidate
      |> Map.put(:name, "[REDACTED - CONFIDENCE #{round(confidence * 100)}%]")
      |> Map.put(:email, "[HYPOTHESIS ONLY]")
      |> Map.put(:title, "[INFERRED - UNVALIDATED]")
    else
      candidate
    end
  end

  def redact_pii_if_needed(candidate, _confidence), do: candidate

  @doc """
  Format company name with confidence indicator.

  Returns map with:
  - display_name: Safe display string
  - confidence: Numeric confidence
  - warning: Epistemic warning (if any)
  - raw_name: Original company name

  Thresholds:
  - < 0.50: "[Company Signal]" (no raw name)
  - 0.50-0.60: "⚠️ Company Name" with warning
  - > 0.60: Raw name with confidence

  ## Examples

      iex> format_company_safe("Acme Corp", 0.45)
      %{display_name: "[Company Signal]", confidence: 0.45, warning: "Low confidence...", raw_name: "Acme Corp"}

      iex> format_company_safe("Acme Corp", 0.75)
      %{display_name: "Acme Corp", confidence: 0.75, warning: nil, raw_name: "Acme Corp"}
  """
  def format_company_safe(nil, _confidence), do: nil

  def format_company_safe(company_name, confidence) when is_number(confidence) do
    cond do
      confidence < @company_confidence_threshold ->
        %{
          display_name: "[Company Signal]",
          confidence: confidence,
          warning: "Low confidence (#{round(confidence * 100)}%) - verify before outreach",
          raw_name: company_name
        }

      confidence < 0.60 ->
        %{
          display_name: "⚠️ #{company_name}",
          confidence: confidence,
          warning: "Medium confidence - correlate with other signals",
          raw_name: company_name
        }

      true ->
        %{
          display_name: company_name,
          confidence: confidence,
          warning: nil,
          raw_name: company_name
        }
    end
  end

  def format_company_safe(company_name, _confidence) do
    %{
      display_name: company_name,
      confidence: nil,
      warning: "Confidence unavailable",
      raw_name: company_name
    }
  end

  @doc """
  Add epistemic metadata to API responses.

  Adds _epistemic field with:
  - epistemic_status: "inferred" | "hypothesis" | "abstained"
  - signal_strength: 0-100 integer
  - abstention_state: atom
  - warning: string (if applicable)
  - compliance: GDPR reference

  ## Examples

      iex> add_epistemic_metadata(%{data: ...}, %{abstention: %{state: :proceed}, confidence_level: 0.8})
      %{data: ..., _epistemic: %{epistemic_status: "inferred", signal_strength: 80, ...}}
  """
  def add_epistemic_metadata(response, %{abstention: abstention, confidence_level: confidence}) do
    Map.put(response, :_epistemic, %{
      epistemic_status: epistemic_status(abstention.state),
      signal_strength: round(confidence * 100),
      abstention_state: abstention.state,
      warning: epistemic_warning(abstention.state),
      compliance: "GDPR Article 22 - Right to Explanation"
    })
  end

  def add_epistemic_metadata(response, _inference), do: response

  # Private helpers

  defp epistemic_status(:proceed), do: "inferred"
  defp epistemic_status(:role_cluster_only), do: "hypothesis"
  defp epistemic_status(_), do: "abstained"

  defp epistemic_warning(:proceed), do: nil

  defp epistemic_warning(:role_cluster_only),
    do: "Cluster-level hypothesis. Specific role unavailable."

  defp epistemic_warning(_),
    do: "Insufficient data quality. System abstained to prevent false claims."
end

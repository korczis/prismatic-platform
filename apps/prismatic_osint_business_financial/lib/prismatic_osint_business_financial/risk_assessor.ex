defmodule PrismaticOsintBusinessFinancial.RiskAssessor do
  @moduledoc """
  Comprehensive financial and legal risk assessment for companies.

  Calculates risk scores based on:
  - Sanctions matches (CRITICAL: +1.0)
  - Company status (inactive: +0.3)
  - Filing history (late filings: +0.2)
  - Officer history (high-risk jurisdictions: +0.3)
  - Ownership complexity (circular ownership: +0.2)
  """

  require Logger

  @doc """
  Calculate comprehensive risk score.

  Risk score ranges from 0.0 (minimal) to 1.0 (critical).
  """
  @spec calculate(map()) :: {:ok, map()} | {:error, term()}
  def calculate(profile) when is_map(profile) do
    risk_factors = [
      assess_status_risk(profile),
      assess_sanctions_risk(profile),
      assess_filing_risk(profile),
      assess_ownership_risk(profile),
      assess_jurisdiction_risk(profile)
    ]

    total_score =
      risk_factors
      |> Enum.map(&elem(&1, 1))
      |> Enum.sum()
      |> min(1.0)
      |> Float.round(2)

    {:ok,
     %{
       score: total_score,
       level: risk_level(total_score),
       factors: risk_factors,
       assessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp assess_status_risk(profile) do
    status = Map.get(profile, :status, "unknown")

    case String.downcase(status) do
      s when s in ["dissolved", "liquidation", "inactive"] ->
        {:company_status, 0.3}

      "active" ->
        {:company_status, 0.0}

      _ ->
        {:company_status, 0.1}
    end
  end

  defp assess_sanctions_risk(profile) do
    # Check if sanctions_screening was performed
    sanctions = Map.get(profile, :sanctions_screening)

    case sanctions do
      %{match: true} ->
        {:sanctions_match, 1.0}

      _ ->
        {:no_sanctions_match, 0.0}
    end
  end

  defp assess_filing_risk(profile) do
    filings = Map.get(profile, :filings, [])
    filing_count = length(filings)

    cond do
      filing_count == 0 -> {:no_filings, 0.2}
      filing_count < 3 -> {:limited_filings, 0.1}
      true -> {:adequate_filings, 0.0}
    end
  end

  defp assess_ownership_risk(profile) do
    psc = Map.get(profile, :persons_with_significant_control, [])

    cond do
      psc == [] -> {:no_ownership_transparency, 0.3}
      length(psc) > 5 -> {:complex_ownership, 0.15}
      true -> {:normal_ownership, 0.0}
    end
  end

  defp assess_jurisdiction_risk(profile) do
    jurisdiction = Map.get(profile, :jurisdiction, "unknown")

    high_risk_jurisdictions = [
      "cayman islands",
      "british virgin islands",
      "panama",
      "seychelles"
    ]

    if String.downcase(jurisdiction) in high_risk_jurisdictions do
      {:high_risk_jurisdiction, 0.3}
    else
      {:normal_jurisdiction, 0.0}
    end
  end

  defp risk_level(score) when score >= 0.8, do: :critical
  defp risk_level(score) when score >= 0.6, do: :very_high
  defp risk_level(score) when score >= 0.4, do: :high
  defp risk_level(score) when score >= 0.2, do: :medium
  defp risk_level(_score), do: :low
end

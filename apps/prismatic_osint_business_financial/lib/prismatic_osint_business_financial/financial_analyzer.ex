defmodule PrismaticOsintBusinessFinancial.FinancialAnalyzer do
  @moduledoc """
  Financial health analysis from available company filings.

  Analyzes financial indicators from:
  - UK Companies House accounts
  - SEC EDGAR filings (10-K, 10-Q)
  - Financial ratios and trends
  """

  require Logger

  @doc """
  Analyze financial health from available data.
  """
  @spec analyze_financial_health(map()) :: {:ok, map()} | {:error, term()}
  def analyze_financial_health(profile) do
    filings = Map.get(profile, :filings, [])

    health = %{
      filing_compliance: assess_filing_compliance(filings),
      financial_indicators: extract_financial_indicators(profile),
      trends: analyze_trends(filings),
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, health}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp assess_filing_compliance(filings) do
    recent_filings = Enum.take(filings, 5)

    %{
      recent_filing_count: length(recent_filings),
      compliance_status: if(length(recent_filings) >= 3, do: :compliant, else: :non_compliant)
    }
  end

  defp extract_financial_indicators(profile) do
    # Extract from UK accounts or SEC filings
    basic_info = Map.get(profile, :basic_info, %{})
    accounts = Map.get(basic_info, :accounts)

    if accounts do
      %{
        last_accounts_date: accounts.last_accounts,
        next_accounts_due: accounts.next_due,
        accounts_overdue: accounts.overdue
      }
    else
      %{indicators_available: false}
    end
  end

  defp analyze_trends(filings) do
    %{
      filing_frequency: calculate_filing_frequency(filings),
      trend: if(length(filings) > 5, do: :stable, else: :limited_data)
    }
  end

  defp calculate_filing_frequency(filings) when length(filings) >= 2 do
    # Simplified frequency calculation
    :annual
  end

  defp calculate_filing_frequency(_filings), do: :unknown
end

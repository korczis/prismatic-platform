defmodule PrismaticPresales.MA.ValuationEngine do
  @moduledoc """
  M&A Valuation Engine for comprehensive financial analysis.

  Implements DCF, multiples-based, and precedent transaction valuation methodologies.
  """

  @type valuation_result :: %{
          methodology: String.t(),
          enterprise_value: Decimal.t(),
          equity_value: Decimal.t(),
          assumptions: map()
        }

  @default_projection_years 5
  @default_terminal_growth 0.025
  @default_risk_free_rate 0.045
  @default_market_risk_premium 0.065

  @doc """
  Performs comprehensive valuation using multiple methodologies.
  """
  @spec perform_valuation(map(), keyword()) ::
          {:ok, map()} | {:error, String.t()}
  def perform_valuation(financial_data, opts \\ []) do
    projection_years = Keyword.get(opts, :projection_years, @default_projection_years)
    terminal_growth = Keyword.get(opts, :terminal_growth, @default_terminal_growth)

    with {:ok, dcf} <- calculate_dcf(financial_data, projection_years, terminal_growth),
         {:ok, multiples} <- calculate_multiples_valuation(financial_data),
         {:ok, precedent} <- calculate_precedent_transactions(financial_data) do
      consolidated = consolidate_valuations(dcf, multiples, precedent)

      {:ok,
       %{
         dcf_valuation: dcf,
         multiples_valuation: multiples,
         precedent_transactions: precedent,
         consolidated: consolidated,
         recommendation: generate_recommendation(consolidated),
         valuation_date: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  @doc """
  Calculates DCF (Discounted Cash Flow) valuation.
  """
  @spec calculate_dcf(map(), pos_integer(), float()) ::
          {:ok, valuation_result()} | {:error, String.t()}
  def calculate_dcf(financial_data, projection_years, terminal_growth) do
    wacc = calculate_wacc(financial_data)
    cash_flows = project_cash_flows(financial_data, projection_years)

    present_values =
      cash_flows
      |> Enum.with_index(1)
      |> Enum.map(fn {cf, year} ->
        Decimal.div(cf, Decimal.from_float(:math.pow(1 + wacc, year)))
      end)

    terminal_cf = List.last(cash_flows)

    terminal_value =
      Decimal.div(
        Decimal.mult(terminal_cf, Decimal.from_float(1 + terminal_growth)),
        Decimal.from_float(wacc - terminal_growth)
      )

    terminal_pv =
      Decimal.div(terminal_value, Decimal.from_float(:math.pow(1 + wacc, projection_years)))

    enterprise_value = Decimal.add(Enum.reduce(present_values, Decimal.new(0), &Decimal.add/2), terminal_pv)
    net_debt = Map.get(financial_data, :net_debt, Decimal.new(0))
    equity_value = Decimal.sub(enterprise_value, net_debt)

    {:ok,
     %{
       methodology: "DCF",
       enterprise_value: enterprise_value,
       equity_value: equity_value,
       terminal_value: terminal_value,
       terminal_pv: terminal_pv,
       wacc: wacc,
       terminal_growth: terminal_growth,
       assumptions: %{
         projection_years: projection_years,
         terminal_growth: terminal_growth,
         wacc: wacc
       }
     }}
  end

  @doc """
  Calculates multiples-based valuation.
  """
  @spec calculate_multiples_valuation(map()) ::
          {:ok, valuation_result()} | {:error, String.t()}
  def calculate_multiples_valuation(financial_data) do
    revenue = Map.get(financial_data, :revenue, Decimal.new(0))
    ebitda = Map.get(financial_data, :ebitda, Decimal.new(0))

    # Industry average multiples (can be made configurable)
    revenue_multiple = Map.get(financial_data, :industry_revenue_multiple, 3.0)
    ebitda_multiple = Map.get(financial_data, :industry_ebitda_multiple, 12.0)

    ev_revenue = Decimal.mult(revenue, Decimal.from_float(revenue_multiple))
    ev_ebitda = Decimal.mult(ebitda, Decimal.from_float(ebitda_multiple))

    # Weighted average (60% EBITDA, 40% Revenue)
    enterprise_value =
      Decimal.add(
        Decimal.mult(ev_ebitda, Decimal.from_float(0.6)),
        Decimal.mult(ev_revenue, Decimal.from_float(0.4))
      )

    net_debt = Map.get(financial_data, :net_debt, Decimal.new(0))
    equity_value = Decimal.sub(enterprise_value, net_debt)

    {:ok,
     %{
       methodology: "Trading Multiples",
       enterprise_value: enterprise_value,
       equity_value: equity_value,
       ev_revenue: ev_revenue,
       ev_ebitda: ev_ebitda,
       assumptions: %{
         revenue_multiple: revenue_multiple,
         ebitda_multiple: ebitda_multiple,
         weight_ebitda: 0.6,
         weight_revenue: 0.4
       }
     }}
  end

  @doc """
  Analyzes precedent transactions for valuation benchmarks.
  """
  @spec calculate_precedent_transactions(map()) ::
          {:ok, map()} | {:error, String.t()}
  def calculate_precedent_transactions(financial_data) do
    revenue = Map.get(financial_data, :revenue, Decimal.new(0))
    ebitda = Map.get(financial_data, :ebitda, Decimal.new(0))

    # Precedent transaction multiples (would come from database in production)
    precedent_multiples = %{
      revenue: %{low: 2.5, median: 3.5, high: 5.0},
      ebitda: %{low: 10.0, median: 14.0, high: 18.0}
    }

    revenue_range = %{
      low: Decimal.mult(revenue, Decimal.from_float(precedent_multiples.revenue.low)),
      median: Decimal.mult(revenue, Decimal.from_float(precedent_multiples.revenue.median)),
      high: Decimal.mult(revenue, Decimal.from_float(precedent_multiples.revenue.high))
    }

    ebitda_range = %{
      low: Decimal.mult(ebitda, Decimal.from_float(precedent_multiples.ebitda.low)),
      median: Decimal.mult(ebitda, Decimal.from_float(precedent_multiples.ebitda.median)),
      high: Decimal.mult(ebitda, Decimal.from_float(precedent_multiples.ebitda.high))
    }

    {:ok,
     %{
       methodology: "Precedent Transactions",
       revenue_range: revenue_range,
       ebitda_range: ebitda_range,
       multiples: precedent_multiples
     }}
  end

  @doc """
  Performs sensitivity analysis on key valuation drivers.
  """
  @spec sensitivity_analysis(map(), keyword()) :: {:ok, map()}
  def sensitivity_analysis(financial_data, opts \\ []) do
    wacc_range = Keyword.get(opts, :wacc_range, [0.08, 0.09, 0.10, 0.11, 0.12])
    terminal_growth_range = Keyword.get(opts, :terminal_growth_range, [0.01, 0.02, 0.025, 0.03, 0.035])

    matrix =
      for wacc <- wacc_range,
          tg <- terminal_growth_range do
        {:ok, result} = calculate_dcf(financial_data, 5, tg)
        {wacc, tg, result.equity_value}
      end

    {:ok,
     %{
       wacc_range: wacc_range,
       terminal_growth_range: terminal_growth_range,
       sensitivity_matrix: matrix
     }}
  end

  # Private functions

  defp calculate_wacc(financial_data) do
    cost_of_equity = calculate_cost_of_equity(financial_data)
    cost_of_debt = Map.get(financial_data, :cost_of_debt, 0.05)
    tax_rate = Map.get(financial_data, :tax_rate, 0.25)
    debt_ratio = Map.get(financial_data, :debt_ratio, 0.3)
    equity_ratio = 1 - debt_ratio

    equity_ratio * cost_of_equity + debt_ratio * cost_of_debt * (1 - tax_rate)
  end

  defp calculate_cost_of_equity(financial_data) do
    beta = Map.get(financial_data, :beta, 1.2)
    @default_risk_free_rate + beta * @default_market_risk_premium
  end

  defp project_cash_flows(financial_data, years) do
    base_fcf = Map.get(financial_data, :free_cash_flow, Decimal.new(10_000_000))
    growth_rate = Map.get(financial_data, :growth_rate, 0.10)

    Enum.map(1..years, fn year ->
      Decimal.mult(base_fcf, Decimal.from_float(:math.pow(1 + growth_rate, year)))
    end)
  end

  defp consolidate_valuations(dcf, multiples, precedent) do
    # Weighted average: DCF 40%, Multiples 35%, Precedent 25%
    dcf_weight = 0.40
    multiples_weight = 0.35
    _precedent_weight = 0.25

    dcf_value = dcf.equity_value
    multiples_value = multiples.equity_value
    precedent_median = precedent.ebitda_range.median

    weighted_value =
      Decimal.add(
        Decimal.add(
          Decimal.mult(dcf_value, Decimal.from_float(dcf_weight)),
          Decimal.mult(multiples_value, Decimal.from_float(multiples_weight))
        ),
        Decimal.mult(precedent_median, Decimal.from_float(0.25))
      )

    low_range = Decimal.mult(weighted_value, Decimal.from_float(0.85))
    high_range = Decimal.mult(weighted_value, Decimal.from_float(1.15))

    %{
      fair_value_estimate: weighted_value,
      low_range: low_range,
      high_range: high_range,
      confidence_level: calculate_confidence_level(dcf, multiples, precedent),
      methodology_weights: %{dcf: dcf_weight, multiples: multiples_weight, precedent: 0.25}
    }
  end

  defp calculate_confidence_level(dcf, multiples, _precedent) do
    # Calculate variance between methodologies
    dcf_value = Decimal.to_float(dcf.equity_value)
    multiples_value = Decimal.to_float(multiples.equity_value)

    variance = abs(dcf_value - multiples_value) / max(dcf_value, multiples_value)

    cond do
      variance < 0.1 -> 0.90
      variance < 0.2 -> 0.75
      variance < 0.3 -> 0.60
      true -> 0.45
    end
  end

  defp generate_recommendation(consolidated) do
    confidence = consolidated.confidence_level

    recommendation_text =
      cond do
        confidence >= 0.80 -> "HIGH CONFIDENCE"
        confidence >= 0.60 -> "MODERATE CONFIDENCE"
        true -> "LOW CONFIDENCE - ADDITIONAL ANALYSIS RECOMMENDED"
      end

    %{
      recommendation: recommendation_text,
      fair_value: consolidated.fair_value_estimate,
      range: "#{format_value(consolidated.low_range)} - #{format_value(consolidated.high_range)}",
      confidence: confidence
    }
  end

  defp format_value(decimal) do
    value = Decimal.to_float(decimal) / 1_000_000
    "$#{Float.round(value, 1)}M"
  end
end

defmodule PrismaticCompetitiveIntelligence.Synthesizer.OpportunityIdentifier do
  @moduledoc """
  Strategic opportunity identification from fused market intelligence.

  Analyzes competitive gaps, market trends, and innovation signals to
  identify actionable business opportunities.
  """

  @doc """
  Identify strategic opportunities from fused intelligence data.
  """
  @spec identify_opportunities(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def identify_opportunities(fused_data, _opts \\ %{}) do
    opportunities =
      [
        analyze_market_gaps(fused_data),
        analyze_technology_opportunities(fused_data),
        analyze_customer_opportunities(fused_data)
      ]
      |> List.flatten()
      |> Enum.sort_by(& &1.score, :desc)

    {:ok, opportunities}
  end

  defp analyze_market_gaps(fused_data) do
    market = Map.get(fused_data, :market_intelligence, %{})
    segments = Map.get(market, :segment_analysis, %{})

    Enum.flat_map(segments, fn {segment, data} ->
      growth = Map.get(data, :growth, "0%")

      if parse_growth(growth) > 15.0 do
        [
          %{
            type: :market_gap,
            segment: segment,
            score: parse_growth(growth) / 100,
            description: "High-growth segment #{segment} at #{growth}",
            timeline: "6-12 months"
          }
        ]
      else
        []
      end
    end)
  end

  defp analyze_technology_opportunities(fused_data) do
    tech = Map.get(fused_data, :technology_analysis, %{})
    gaps = Map.get(tech, :technology_gaps, [])

    Enum.map(gaps, fn gap ->
      %{
        type: :technology_opportunity,
        area: gap,
        score: 0.7,
        description: "Technology gap in #{inspect(gap)}",
        timeline: "12-18 months"
      }
    end)
  end

  defp analyze_customer_opportunities(_fused_data) do
    []
  end

  defp parse_growth(growth) when is_binary(growth) do
    growth
    |> String.replace("%", "")
    |> Float.parse()
    |> case do
      {value, _} -> value
      :error -> 0.0
    end
  end

  defp parse_growth(_), do: 0.0
end

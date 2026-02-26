defmodule PrismaticCompetitiveIntelligence.Synthesizer.StrategicGapAnalyzer do
  @moduledoc """
  Strategic gap analysis for competitive intelligence.

  Identifies gaps between current capabilities and market requirements,
  competitive weaknesses, and strategic opportunities.
  """

  @doc """
  Analyze strategic gaps from fused intelligence data.
  """
  @spec analyze_gaps(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def analyze_gaps(fused_data, _opts \\ %{}) do
    gaps =
      [
        identify_capability_gaps(fused_data),
        identify_market_coverage_gaps(fused_data),
        identify_technology_gaps(fused_data)
      ]
      |> List.flatten()
      |> Enum.sort_by(& &1.priority_score, :desc)

    {:ok, gaps}
  end

  defp identify_capability_gaps(fused_data) do
    competitive = Map.get(fused_data, :competitive_landscape, %{})
    vendors = Map.get(competitive, :vendor_profiles, [])

    Enum.flat_map(vendors, fn vendor ->
      weaknesses = Map.get(vendor, :weaknesses, [])

      Enum.map(weaknesses, fn weakness ->
        %{
          type: :capability_gap,
          area: weakness,
          vendor: Map.get(vendor, :vendor, :unknown),
          priority_score: 0.7,
          description: "Capability gap in #{inspect(weakness)} area",
          remediation: "Invest in #{inspect(weakness)} capabilities"
        }
      end)
    end)
  end

  defp identify_market_coverage_gaps(fused_data) do
    market = Map.get(fused_data, :market_intelligence, %{})
    segments = Map.get(market, :segment_analysis, %{})

    segments
    |> Enum.filter(fn {_segment, data} ->
      competition = Map.get(data, :competitive_landscape, %{})
      Map.get(competition, :intensity, :high) == :low
    end)
    |> Enum.map(fn {segment, _data} ->
      %{
        type: :market_coverage,
        area: segment,
        vendor: :self,
        priority_score: 0.8,
        description: "Underserved market segment: #{segment}",
        remediation: "Develop targeted offering for #{segment}"
      }
    end)
  end

  defp identify_technology_gaps(fused_data) do
    tech = Map.get(fused_data, :technology_analysis, %{})
    gaps = Map.get(tech, :technology_gaps, [])

    Enum.map(gaps, fn gap ->
      %{
        type: :technology_gap,
        area: gap,
        vendor: :industry,
        priority_score: 0.6,
        description: "Technology gap: #{inspect(gap)}",
        remediation: "Research and develop #{inspect(gap)} capabilities"
      }
    end)
  end
end

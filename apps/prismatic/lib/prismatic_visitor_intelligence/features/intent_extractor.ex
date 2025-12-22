defmodule PrismaticVisitorIntelligence.Features.IntentExtractor do
  @moduledoc """
  Stub module for extracting intent signals from visitor behavior data.

  Analyzes visitor actions to infer purchase/conversion intent.
  """

  @doc """
  Extracts intent signals from behavior data.

  Returns a map with intent indicators and confidence scores.
  """
  @spec extract(map()) :: map()
  def extract(data) when is_map(data) do
    %{
      high_intent_pages: extract_high_intent_pages(data),
      pricing_views: Map.get(data, :pricing_views, 0),
      demo_requests: Map.get(data, :demo_requests, 0),
      content_downloads: Map.get(data, :content_downloads, 0),
      return_visits: Map.get(data, :return_visits, 0),
      intent_score: calculate_intent_score(data)
    }
  end

  def extract(_), do: %{intent_score: 0.0}

  defp extract_high_intent_pages(data) do
    Map.get(data, :pages_visited, [])
    |> Enum.filter(&high_intent_page?/1)
  end

  defp high_intent_page?(page) when is_binary(page) do
    String.contains?(page, ["pricing", "demo", "contact", "trial", "buy", "quote"])
  end

  defp high_intent_page?(_), do: false

  defp calculate_intent_score(data) do
    base = 0.0
    pricing = if Map.get(data, :pricing_views, 0) > 0, do: 0.3, else: 0.0
    demo = if Map.get(data, :demo_requests, 0) > 0, do: 0.4, else: 0.0
    returns = min(Map.get(data, :return_visits, 0) * 0.1, 0.3)

    min(base + pricing + demo + returns, 1.0)
  end
end

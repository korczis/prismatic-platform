defmodule PrismaticVisitorIntelligence.Features.TimingExtractor do
  @moduledoc """
  Stub module for extracting timing-related features from visitor behavior.

  Analyzes temporal patterns in visitor activity.
  """

  @doc """
  Extracts timing features from behavior data.

  Returns a map with timing indicators.
  """
  @spec extract(map()) :: map()
  def extract(data) when is_map(data) do
    %{
      session_duration_seconds: Map.get(data, :session_duration_seconds, 0),
      time_on_page_seconds: Map.get(data, :time_on_page_seconds, 0),
      visit_frequency: Map.get(data, :visit_frequency, 0),
      recency_days: calculate_recency(data),
      business_hours: is_business_hours?(data),
      timing_score: calculate_timing_score(data)
    }
  end

  def extract(_), do: %{timing_score: 0.0}

  defp calculate_recency(data) do
    case Map.get(data, :last_visit) do
      nil -> 999
      last_visit when is_struct(last_visit, DateTime) ->
        DateTime.diff(DateTime.utc_now(), last_visit, :day)
      _ -> 999
    end
  end

  defp is_business_hours?(data) do
    case Map.get(data, :last_visit) do
      nil -> false
      last_visit when is_struct(last_visit, DateTime) ->
        hour = last_visit.hour
        hour >= 9 and hour <= 17
      _ -> false
    end
  end

  defp calculate_timing_score(data) do
    session_score = min(Map.get(data, :session_duration_seconds, 0) / 300, 0.3)
    recency_score = max(0.3 - (calculate_recency(data) / 30 * 0.3), 0.0)
    frequency_score = min(Map.get(data, :visit_frequency, 0) * 0.1, 0.4)

    min(session_score + recency_score + frequency_score, 1.0)
  end
end

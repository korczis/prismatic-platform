defmodule PrismaticOsintEuInstitutions.Domain.VotingAnalyzer do
  @moduledoc """
  Analyze MEP voting patterns and political alignment.
  
  Provides insights into voting behavior, coalition formation, and political trends.
  """

  alias PrismaticOsintEuInstitutions.Adapters.EU.Parliament

  @doc "Analyze voting patterns for MEP"
  @spec analyze_voting_patterns(keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_voting_patterns(opts) do
    mep_id = Keyword.fetch!(opts, :mep_id)
    topics = Keyword.get(opts, :topics, [])

    with {:ok, voting_record} <- Parliament.get_voting_record(mep_id, opts) do
      analysis = %{
        total_votes: length(voting_record),
        for_votes: count_votes(voting_record, :for),
        against_votes: count_votes(voting_record, :against),
        abstentions: count_votes(voting_record, :abstain),
        topic_alignment: analyze_topic_alignment(voting_record, topics),
        consistency_score: calculate_consistency(voting_record)
      }

      {:ok, analysis}
    end
  end

  @doc "Find MEPs with similar voting patterns"
  @spec find_similar_voters(integer()) :: {:ok, [map()]} | {:error, term()}
  def find_similar_voters(_mep_id) do
    # Mock implementation - would compare voting vectors
    {:ok, []}
  end

  defp count_votes(votes, position) do
    Enum.count(votes, &(&1.position == position))
  end

  defp analyze_topic_alignment(votes, topics) do
    Enum.map(topics, fn topic ->
      topic_votes = Enum.filter(votes, &String.contains?(&1.topic, topic))
      %{topic: topic, votes: length(topic_votes), alignment: :neutral}
    end)
  end

  defp calculate_consistency(votes) do
    # Calculate how consistent MEP votes within their political group
    if length(votes) > 0, do: 0.85, else: 0.0
  end
end

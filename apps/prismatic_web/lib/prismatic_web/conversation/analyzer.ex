defmodule PrismaticWeb.Conversation.Analyzer do
  @moduledoc """
  High-level conversation analysis orchestrator.

  Combines sentiment analysis, fallacy detection, and entity extraction
  to provide comprehensive conversation insights.
  """

  alias PrismaticWeb.Conversation.FallacyDetector
  alias PrismaticWeb.Conversation.SentimentAnalyzer

  @doc """
  Analyze a conversation text comprehensively.

  Returns a map with:
    * `sentiment` - Sentiment analysis results
    * `fallacies` - Detected argumentation fallacies
    * `entities` - Extracted entities (people, places, etc.)
    * `topics` - Identified topics
    * `summary` - High-level summary
  """
  @spec analyze(term(), term()) :: term()
  def analyze(text, conversation_id \\ nil) do
    %{
      sentiment: SentimentAnalyzer.analyze(text),
      fallacies: FallacyDetector.detect(text),
      entities: extract_entities(text),
      topics: extract_topics(text),
      summary: generate_summary(text),
      conversation_id: conversation_id,
      analyzed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  @doc """
  Analyze a series of conversation segments over time.
  """
  @spec analyze_conversation(term()) :: term()
  def analyze_conversation(segments) when is_list(segments) do
    texts = Enum.map(segments, & &1.text)

    %{
      segments: Enum.map(segments, &analyze(&1.text, &1.id)),
      sentiment_trend: SentimentAnalyzer.analyze_trend(texts),
      fallacy_trend: FallacyDetector.analyze_trend(texts),
      overall_summary: generate_conversation_summary(segments)
    }
  end

  @doc """
  Generate conversation insights and recommendations.
  """
  @spec generate_insights(term()) :: term()
  def generate_insights(analysis) do
    %{
      communication_quality: assess_communication_quality(analysis),
      recommendations: generate_recommendations(analysis),
      key_issues: identify_key_issues(analysis),
      highlights: identify_highlights(analysis)
    }
  end

  # Private Functions

  defp extract_entities(text) do
    # Phase 1: Simple pattern matching
    # Phase 2: NER (Named Entity Recognition) using ML models

    %{
      people: extract_people(text),
      organizations: extract_organizations(text),
      locations: extract_locations(text),
      dates: extract_dates(text)
    }
  end

  defp extract_people(text) do
    # Simple capitalized word patterns (Phase 1)
    text
    |> String.split()
    |> Enum.filter(&capitalized?/1)
    |> Enum.take(10)
  end

  defp extract_organizations(_text) do
    # Placeholder for Phase 2
    []
  end

  defp extract_locations(_text) do
    # Placeholder for Phase 2
    []
  end

  defp extract_dates(_text) do
    # Placeholder for Phase 2
    []
  end

  defp capitalized?(word) do
    String.match?(word, ~r/^[A-Z][a-z]+$/)
  end

  defp extract_topics(text) do
    # Phase 1: Keyword extraction
    # Phase 2: Topic modeling (LDA, etc.)

    words = String.split(text, ~r/\W+/, trim: true)

    words
    |> Enum.map(&String.downcase/1)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_word, count} -> count end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {word, count} -> %{word: word, frequency: count} end)
  end

  defp generate_summary(text) when byte_size(text) < 100 do
    text
  end

  defp generate_summary(text) do
    # Phase 1: Simple truncation
    # Phase 2: Extractive/abstractive summarization

    text
    |> String.slice(0, 100)
    |> Kernel.<>("...")
  end

  defp generate_conversation_summary(segments) do
    total_words =
      segments
      |> Enum.map_join(" ", & &1.text)
      |> String.split()
      |> length()

    %{
      segment_count: length(segments),
      total_words: total_words,
      duration: calculate_duration(segments),
      start_time: segments |> List.first() |> Map.get(:timestamp),
      end_time: segments |> List.last() |> Map.get(:timestamp)
    }
  end

  defp calculate_duration(segments) do
    first = List.first(segments)
    last = List.last(segments)

    if first && last && first.timestamp && last.timestamp do
      DateTime.diff(last.timestamp, first.timestamp, :second)
    else
      0
    end
  end

  defp assess_communication_quality(analysis) do
    sentiment_score = get_in(analysis, [:sentiment, :score]) || 0.0
    fallacy_count = length(Map.get(analysis, :fallacies) || [])

    base_score = 0.5
    sentiment_impact = sentiment_score * 0.3
    fallacy_penalty = min(fallacy_count * 0.1, 0.4)

    score = base_score + sentiment_impact - fallacy_penalty
    score = max(min(score, 1.0), 0.0)

    %{
      score: score,
      rating: rating_from_score(score),
      factors: %{
        sentiment_contribution: sentiment_impact,
        fallacy_penalty: fallacy_penalty
      }
    }
  end

  defp rating_from_score(score) when score >= 0.8, do: :excellent
  defp rating_from_score(score) when score >= 0.6, do: :good
  defp rating_from_score(score) when score >= 0.4, do: :fair
  defp rating_from_score(_), do: :poor

  defp generate_recommendations(analysis) do
    recommendations = []

    # Sentiment-based recommendations
    recommendations =
      case get_in(analysis, [:sentiment, :polarity]) do
        :negative ->
          recommendations ++
            ["Consider addressing negative sentiment", "Focus on positive framing"]

        _ ->
          recommendations
      end

    # Fallacy-based recommendations
    recommendations =
      if length(Map.get(analysis, :fallacies) || []) > 0 do
        fallacy_types =
          analysis
          |> Map.get(:fallacies)
          |> Enum.map(& &1.type)
          |> Enum.uniq()
          |> Enum.take(3)

        recommendations ++
          ["Address detected fallacies: #{Enum.join(fallacy_types, ", ")}"]
      else
        recommendations
      end

    recommendations
  end

  defp identify_key_issues(analysis) do
    issues = []

    # High severity fallacies
    high_severity_fallacies = Enum.filter(Map.get(analysis, :fallacies, []), &(&1.severity > 0.7))

    issues =
      if high_severity_fallacies == [] do
        issues
      else
        issues ++ [%{type: :fallacy, severity: :high, count: length(high_severity_fallacies)}]
      end

    # Negative sentiment
    issues =
      case get_in(analysis, [:sentiment, :polarity]) do
        :negative ->
          issues ++
            [
              %{
                type: :sentiment,
                polarity: :negative,
                score: get_in(analysis, [:sentiment, :score])
              }
            ]

        _ ->
          issues
      end

    issues
  end

  defp identify_highlights(analysis) do
    highlights = []

    # Positive sentiment
    highlights =
      case get_in(analysis, [:sentiment, :polarity]) do
        :positive ->
          highlights ++
            [
              %{
                type: :sentiment,
                message: "Positive conversation tone detected",
                score: get_in(analysis, [:sentiment, :score])
              }
            ]

        _ ->
          highlights
      end

    # Clean reasoning (no fallacies)
    highlights =
      if Enum.empty?(Map.get(analysis, :fallacies) || []) do
        highlights ++ [%{type: :reasoning, message: "Logical and well-reasoned discussion"}]
      else
        highlights
      end

    highlights
  end
end

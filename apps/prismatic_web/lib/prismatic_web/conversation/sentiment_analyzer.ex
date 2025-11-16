defmodule PrismaticWeb.Conversation.SentimentAnalyzer do
  @moduledoc """
  Real-time sentiment analysis for conversation transcripts.

  Phase 1: Lexicon-based approach
  Phase 2: ML model integration (Nx/Bumblebee)
  """

  @positive_lexicon ~w(
    good great excellent wonderful amazing fantastic happy joy delightful
    pleased satisfied love appreciate thank grateful positive success win
    beautiful brilliant perfect awesome superb marvelous spectacular
    comfortable confident optimistic hopeful cheerful excited enthusiastic
  )

  @negative_lexicon ~w(
    bad terrible awful horrible disappointing sad angry frustrating hate
    dislike unhappy upset worried concerned anxious stressed depressed
    miserable painful difficult poor wrong fail failed failure
    unacceptable unpleasant uncomfortable negative problem issue
  )

  @intensifiers ~w(very really extremely incredibly absolutely totally completely)

  @negations ~w(not no never none nobody nothing neither nor)

  @doc """
  Analyze sentiment of text.

  Returns a map with:
    * `score` - Sentiment score (-1.0 to 1.0)
    * `polarity` - :positive | :negative | :neutral
    * `positive_count` - Number of positive words
    * `negative_count` - Number of negative words
    * `confidence` - Confidence score (0.0 to 1.0)
  """
  @spec analyze(term()) :: term()
  def analyze(text) when is_binary(text) do
    words = tokenize(text)
    word_count = length(words)

    {positive_count, negative_count, intensified} = count_sentiment_words(words)

    score = calculate_score(positive_count, negative_count, word_count)
    polarity = determine_polarity(score)
    confidence = calculate_confidence(positive_count, negative_count, word_count, intensified)

    %{
      score: score,
      polarity: polarity,
      positive_count: positive_count,
      negative_count: negative_count,
      confidence: confidence,
      word_count: word_count
    }
  end

  def analyze(_), do: neutral_result()

  @doc """
  Analyze sentiment over a time series of texts.

  Returns trend analysis with moving averages.
  """
  @spec analyze_trend(term()) :: term()
  def analyze_trend(texts) when is_list(texts) do
    analyses = Enum.map(texts, &analyze/1)

    scores = Enum.map(analyses, & &1.score)
    avg_score = Enum.sum(scores) / max(length(scores), 1)

    %{
      current: List.last(analyses),
      average: avg_score,
      trend: calculate_trend(scores),
      analyses: analyses
    }
  end

  # Private Functions

  defp tokenize(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, " ")
    |> String.split(~r/\s+/, trim: true)
  end

  defp count_sentiment_words(words) do
    words
    |> Enum.with_index()
    |> Enum.reduce({0, 0, 0}, fn {word, idx}, {pos, neg, intensified} ->
      prev_word = if idx > 0, do: Enum.at(words, idx - 1)
      next_word = if idx < length(words) - 1, do: Enum.at(words, idx + 1)

      multiplier = get_multiplier(prev_word, next_word)
      is_negated = is_negation?(prev_word)

      cond do
        word in @positive_lexicon and !is_negated ->
          {pos + multiplier, neg, intensified + (multiplier - 1)}

        word in @negative_lexicon and !is_negated ->
          {pos, neg + multiplier, intensified + (multiplier - 1)}

        word in @positive_lexicon and is_negated ->
          {pos, neg + multiplier, intensified + (multiplier - 1)}

        word in @negative_lexicon and is_negated ->
          {pos + multiplier, neg, intensified + (multiplier - 1)}

        true ->
          {pos, neg, intensified}
      end
    end)
  end

  defp get_multiplier(prev_word, _next_word) do
    if prev_word in @intensifiers, do: 2, else: 1
  end

  defp is_negation?(word) do
    word in @negations
  end

  defp calculate_score(positive, negative, total) when total > 0 do
    ((positive - negative) / total)
    |> max(-1.0)
    |> min(1.0)
  end

  defp calculate_score(_, _, _), do: 0.0

  defp determine_polarity(score) when score > 0.1, do: :positive
  defp determine_polarity(score) when score < -0.1, do: :negative
  defp determine_polarity(_), do: :neutral

  defp calculate_confidence(positive, negative, total, intensified) do
    sentiment_word_count = positive + negative

    if total > 0 do
      base_confidence = sentiment_word_count / total
      intensifier_boost = min(intensified * 0.1, 0.3)

      min(base_confidence + intensifier_boost, 1.0)
    else
      0.0
    end
  end

  defp calculate_trend(scores) when length(scores) < 2, do: :stable

  defp calculate_trend(scores) do
    recent = Enum.take(scores, -3)
    earlier = scores |> Enum.take(max(length(scores) - 6, 0)) |> Enum.take(3)

    recent_avg = Enum.sum(recent) / max(length(recent), 1)
    earlier_avg = Enum.sum(earlier) / max(length(earlier), 1)

    diff = recent_avg - earlier_avg

    cond do
      diff > 0.1 -> :improving
      diff < -0.1 -> :declining
      true -> :stable
    end
  end

  defp neutral_result do
    %{
      score: 0.0,
      polarity: :neutral,
      positive_count: 0,
      negative_count: 0,
      confidence: 0.0,
      word_count: 0
    }
  end
end

defmodule PrismaticManipulation.Analysis.Engine do
  @moduledoc """
  Deep analysis engine for manipulation patterns.

  Provides comprehensive analysis capabilities for GRAY and BLACK variants:
  - Technique modeling
  - Pattern correlation
  - Behavioral analysis
  - Temporal analysis
  """

  require Logger

  @doc """
  Perform deep analysis of content.

  Requires GRAY or BLACK variant authorization.

  ## Options

  - `:depth` - Analysis depth (:standard, :deep, :comprehensive)
  - `:include_modeling` - Include technique modeling
  - `:correlation` - Perform cross-pattern correlation

  """
  @spec analyze(content :: term(), opts :: keyword()) ::
          {:ok, analysis :: map()} | {:error, term()}
  def analyze(content, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    include_modeling = Keyword.get(opts, :include_modeling, false)
    correlation = Keyword.get(opts, :correlation, true)

    # Run detection first
    with {:ok, detection} <- PrismaticManipulation.Detection.Engine.detect(content, opts) do
      # Perform deep analysis
      analysis = %{
        detection: detection,
        depth: depth,
        linguistic_analysis: analyze_linguistic(content, depth),
        behavioral_analysis: analyze_behavioral(content, depth),
        temporal_analysis: analyze_temporal(content, depth),
        correlation: if(correlation, do: analyze_correlation(detection), else: nil),
        modeling: if(include_modeling, do: model_techniques(detection), else: nil),
        recommendations: generate_analysis_recommendations(detection),
        timestamp: DateTime.utc_now()
      }

      {:ok, analysis}
    end
  end

  # Private analysis functions

  defp analyze_linguistic(content, depth) do
    text = extract_text(content)

    base_analysis = %{
      word_count: length(String.split(text, ~r/\s+/)),
      sentence_count: length(String.split(text, ~r/[.!?]+/)),
      avg_word_length: calculate_avg_word_length(text),
      emotional_words: count_emotional_words(text),
      urgency_markers: count_urgency_markers(text)
    }

    if depth in [:deep, :comprehensive] do
      Map.merge(base_analysis, %{
        readability_score: calculate_readability(text),
        persuasion_markers: find_persuasion_markers(text),
        manipulation_phrases: find_manipulation_phrases(text)
      })
    else
      base_analysis
    end
  end

  defp analyze_behavioral(_content, _depth) do
    # Placeholder for behavioral analysis
    %{
      note: "Behavioral analysis requires user interaction data"
    }
  end

  defp analyze_temporal(_content, _depth) do
    # Placeholder for temporal analysis
    %{
      note: "Temporal analysis requires time-series data"
    }
  end

  defp analyze_correlation(detection) do
    # Analyze correlations between detected techniques
    techniques = detection.technique_matches

    if length(techniques) > 1 do
      pairs =
        for t1 <- techniques, t2 <- techniques, t1.technique.id < t2.technique.id do
          {t1.technique.id, t2.technique.id, calculate_correlation(t1, t2)}
        end

      %{
        technique_pairs: pairs,
        strongest_correlation: Enum.max_by(pairs, &elem(&1, 2), fn -> nil end)
      }
    else
      %{technique_pairs: [], strongest_correlation: nil}
    end
  end

  defp model_techniques(detection) do
    # Model detected techniques for research
    detection.technique_matches
    |> Enum.map(fn match ->
      %{
        technique: match.technique.id,
        model: %{
          category: match.technique.category,
          patterns_matched: match.evidence[:pattern_matches] || 0,
          confidence_factors: ["pattern_match", "heuristic"]
        }
      }
    end)
  end

  defp generate_analysis_recommendations(detection) do
    if detection.detected do
      [
        "Content shows signs of manipulation techniques",
        "Primary technique: #{detection.primary_technique && detection.primary_technique.name}",
        "Recommendation: Apply countermeasures and educate users"
      ]
    else
      ["No significant manipulation patterns detected"]
    end
  end

  # Helper functions

  defp extract_text(content) when is_binary(content), do: content
  defp extract_text(%{text: text}), do: text
  defp extract_text(%{raw: raw}), do: raw
  defp extract_text(content), do: inspect(content)

  defp calculate_avg_word_length(text) do
    words = String.split(text, ~r/\s+/)

    if length(words) > 0 do
      total_length = words |> Enum.map(&String.length/1) |> Enum.sum()
      total_length / length(words)
    else
      0.0
    end
  end

  defp count_emotional_words(text) do
    emotional_patterns = [
      ~r/fear|afraid|scared|terrified/i,
      ~r/angry|furious|outraged/i,
      ~r/sad|depressed|hopeless/i,
      ~r/happy|excited|thrilled/i,
      ~r/love|hate|despise/i
    ]

    Enum.count(emotional_patterns, &Regex.match?(&1, text))
  end

  defp count_urgency_markers(text) do
    urgency_patterns = [
      ~r/now|immediately|urgent|asap/i,
      ~r/limited|hurry|fast/i,
      ~r/don't wait|act now|today only/i
    ]

    Enum.count(urgency_patterns, &Regex.match?(&1, text))
  end

  defp calculate_readability(text) do
    # Simplified Flesch-Kincaid approximation
    words = String.split(text, ~r/\s+/)
    sentences = String.split(text, ~r/[.!?]+/)
    syllables = Enum.sum(Enum.map(words, &count_syllables/1))

    word_count = length(words)
    sentence_count = max(length(sentences), 1)

    if word_count > 0 do
      206.835 - 1.015 * (word_count / sentence_count) - 84.6 * (syllables / word_count)
    else
      0.0
    end
  end

  defp count_syllables(word) do
    # Simple syllable counter
    word
    |> String.downcase()
    |> String.replace(~r/[^a-z]/, "")
    |> String.graphemes()
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.count(fn [a, b] -> vowel?(a) and not vowel?(b) end)
    |> max(1)
  end

  defp vowel?(char), do: char in ["a", "e", "i", "o", "u"]

  defp find_persuasion_markers(text) do
    markers = [
      {"social_proof", ~r/everyone|millions|most people/i},
      {"authority", ~r/expert|scientist|doctor|study shows/i},
      {"scarcity", ~r/limited|only \d+ left|while supplies/i},
      {"urgency", ~r/act now|don't wait|today only/i},
      {"reciprocity", ~r/free gift|complimentary|as a thank you/i}
    ]

    markers
    |> Enum.filter(fn {_name, pattern} -> Regex.match?(pattern, text) end)
    |> Enum.map(&elem(&1, 0))
  end

  defp find_manipulation_phrases(text) do
    phrases = [
      {"fear_appeal", ~r/you could lose|don't let.*happen|protect your/i},
      {"false_authority", ~r/experts agree|scientists say|studies prove/i},
      {"bandwagon", ~r/everyone is|join millions|don't be left/i},
      {"emotional_blackmail", ~r/if you really|don't you care|how could you/i}
    ]

    phrases
    |> Enum.filter(fn {_name, pattern} -> Regex.match?(pattern, text) end)
    |> Enum.map(&elem(&1, 0))
  end

  defp calculate_correlation(t1, t2) do
    # Simple correlation based on confidence similarity
    1.0 - abs(t1.confidence - t2.confidence)
  end
end

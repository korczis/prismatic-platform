defmodule PrismaticWeb.Conversation.FallacyDetector do
  @moduledoc """
  Detects common argumentation fallacies in conversation transcripts.

  Supported fallacies:
  - Ad Hominem - Personal attacks instead of addressing arguments
  - Straw Man - Misrepresenting opponent's position
  - False Dichotomy - Presenting only two options when more exist
  - Slippery Slope - Claiming one action leads to extreme consequences
  - Appeal to Authority - Using authority instead of evidence
  - Appeal to Emotion - Using emotions instead of logic
  - Hasty Generalization - Drawing conclusions from insufficient data
  - Circular Reasoning - Using conclusion as premise
  - Red Herring - Introducing irrelevant information
  - False Cause - Assuming correlation implies causation
  """

  # Fallacy patterns defined as a function to avoid module attribute compilation issues
  defp fallacy_patterns do
    %{
      ad_hominem: [
        ~r/you're (stupid|dumb|an idiot|ignorant|crazy)/i,
        ~r/coming from (someone like )?you/i,
        ~r/says the (person|one) who/i,
        ~r/that's rich coming from/i,
        ~r/look who's talking/i
      ],
      straw_man: [
        ~r/so (you're saying|you think|you believe|you mean)/i,
        ~r/what you're really saying/i,
        ~r/in other words/i,
        ~r/let me get this straight/i
      ],
      false_dichotomy: [
        ~r/either .+ or .+/i,
        ~r/(you're|it's) (with us or against us)/i,
        ~r/if .+ then .+ (otherwise|or else)/i,
        ~r/you (must|have to) (choose|pick|decide) between/i
      ],
      slippery_slope: [
        ~r/if .+ then .+ and then .+ and then/i,
        ~r/before you know it/i,
        ~r/next thing you know/i,
        ~r/this will lead to/i,
        ~r/opens the door to/i
      ],
      appeal_to_authority: [
        ~r/(experts|scientists|studies|research) (say|show|prove)/i,
        ~r/according to (experts|authorities|professionals)/i,
        ~r/the (experts|professionals) agree/i,
        ~r/(leading|top) (experts|scientists) say/i
      ],
      appeal_to_emotion: [
        ~r/think (of|about) the children/i,
        ~r/how would you feel if/i,
        ~r/imagine if/i,
        ~r/won't somebody think of/i,
        ~r/do you really want/i
      ],
      hasty_generalization: [
        ~r/(everyone|everybody|all|always|never) (knows|does|thinks|believes)/i,
        ~r/in my experience/i,
        ~r/from what I've seen/i,
        ~r/clearly|obviously/i
      ],
      circular_reasoning: [
        ~r/because (it is|it's|that's) (true|right|correct)/i,
        ~r/it's (true|right) because/i,
        ~r/by definition/i
      ],
      red_herring: [
        ~r/but what about/i,
        ~r/the real (issue|problem) is/i,
        ~r/let's talk about/i,
        ~r/speaking of/i
      ],
      false_cause: [
        ~r/(since|after|because) .+ (therefore|so|thus)/i,
        ~r/this caused/i,
        ~r/resulted from/i,
        ~r/correlation (is|means)/i
      ]
    }
  end

  @fallacy_descriptions %{
    ad_hominem: "Attacking the person instead of the argument",
    straw_man: "Misrepresenting or oversimplifying an argument to make it easier to attack",
    false_dichotomy: "Presenting only two options when more alternatives exist",
    slippery_slope: "Suggesting that one action will lead to a chain of negative events",
    appeal_to_authority: "Using authority as evidence rather than logical reasoning",
    appeal_to_emotion: "Manipulating emotions rather than using valid reasoning",
    hasty_generalization: "Drawing broad conclusions from limited evidence",
    circular_reasoning: "Using the conclusion as support for the premise",
    red_herring: "Introducing irrelevant information to distract from the main issue",
    false_cause: "Assuming that correlation implies causation"
  }

  @doc """
  Detect fallacies in the given text.

  Returns a list of detected fallacies with their matches and confidence scores.
  """
  @spec detect(term()) :: term()
  def detect(text) when is_binary(text) do
    fallacy_patterns()
    |> Enum.flat_map(fn {fallacy_type, patterns} ->
      matches = find_pattern_matches(text, patterns)

      if matches == [] do
        []
      else
        [
          %{
            type: fallacy_type,
            description: @fallacy_descriptions[fallacy_type],
            matches: matches,
            match_count: length(matches),
            confidence: calculate_confidence(matches, text),
            severity: calculate_severity(fallacy_type, matches)
          }
        ]
      end
    end)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  def detect(_), do: []

  @doc """
  Get description for a fallacy type.
  """
  @spec describe(term()) :: term()
  def describe(fallacy_type) do
    @fallacy_descriptions[fallacy_type]
  end

  @doc """
  Get all supported fallacy types.
  """
  @spec supported_fallacies() :: term()
  def supported_fallacies do
    Map.keys(fallacy_patterns())
  end

  @doc """
  Analyze conversation for fallacy patterns over time.
  """
  @spec analyze_trend(term()) :: term()
  def analyze_trend(texts) when is_list(texts) do
    all_fallacies =
      texts
      |> Enum.with_index()
      |> Enum.flat_map(fn {text, idx} ->
        text
        |> detect()
        |> Enum.map(&Map.put(&1, :text_index, idx))
      end)

    fallacy_counts =
      all_fallacies
      |> Enum.group_by(& &1.type)
      |> Map.new(fn {type, fallacies} ->
        {type, length(fallacies)}
      end)

    %{
      total_count: length(all_fallacies),
      unique_types: length(Map.keys(fallacy_counts)),
      fallacy_counts: fallacy_counts,
      most_common: find_most_common(fallacy_counts),
      trend: calculate_fallacy_trend(all_fallacies, length(texts))
    }
  end

  # Private Functions

  defp find_pattern_matches(text, patterns) do
    patterns
    |> Enum.flat_map(fn pattern ->
      case Regex.scan(pattern, text, capture: :all, return: :index) do
        [] ->
          []

        matches ->
          Enum.map(matches, fn [match_info | _] ->
            {start_pos, length} = match_info
            String.slice(text, start_pos, length)
          end)
      end
    end)
    |> Enum.uniq()
  end

  defp calculate_confidence(matches, text) do
    match_count = length(matches)
    text_length = String.length(text)

    # Base confidence on match frequency and text length
    base = min(match_count / max(div(text_length, 100), 1), 1.0)

    # Boost confidence for multiple matches
    boost = min((match_count - 1) * 0.1, 0.3)

    min(base + boost, 1.0)
  end

  defp calculate_severity(fallacy_type, matches) do
    # Some fallacies are more severe than others
    base_severity =
      case fallacy_type do
        :ad_hominem -> 0.9
        :straw_man -> 0.8
        :false_dichotomy -> 0.7
        :appeal_to_emotion -> 0.6
        _ -> 0.5
      end

    # Increase severity with more matches
    match_multiplier = 1.0 + min(length(matches) * 0.1, 0.5)

    min(base_severity * match_multiplier, 1.0)
  end

  defp find_most_common(fallacy_counts) when fallacy_counts == %{}, do: nil

  defp find_most_common(fallacy_counts) do
    fallacy_counts
    |> Enum.max_by(fn {_type, count} -> count end)
    |> case do
      {type, count} -> %{type: type, count: count}
    end
  end

  defp calculate_fallacy_trend(_fallacies, text_count) when text_count < 2, do: :insufficient_data

  defp calculate_fallacy_trend(fallacies, text_count) do
    mid_point = div(text_count, 2)

    early_count = Enum.count(fallacies, &(&1.text_index < mid_point))

    late_count = Enum.count(fallacies, &(&1.text_index >= mid_point))

    cond do
      late_count > early_count * 1.5 -> :increasing
      early_count > late_count * 1.5 -> :decreasing
      true -> :stable
    end
  end
end

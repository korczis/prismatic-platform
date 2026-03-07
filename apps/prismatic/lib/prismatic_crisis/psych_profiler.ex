defmodule PrismaticCrisis.PsychProfiler do
  @moduledoc """
  Psychological profiling system for understanding opponent behavior patterns.

  Updates and maintains psychological assessments of negotiation opponents based
  on their responses, tracking stress levels, decision-making styles, experience,
  emotional triggers, and motivation factors.

  ## Profiling Algorithm

  The profiler analyzes opponent responses across five behavioral dimensions:

  1. **Stress Level Detection** - Analyzes response patterns for stress
     indicators: exclamation density, negative sentiment, short responses,
     and urgency language. Stress levels inform de-escalation strategy.

  2. **Decision Style Analysis** - Classifies the opponent's decision-making
     approach based on response characteristics:
     - `:analytical` - Data-heavy, structured responses
     - `:intuitive` - Emotion-driven, quick responses
     - `:consensus_seeking` - Reference to others, inclusive language
     - `:decisive` - Short, definitive, action-oriented responses

  3. **Experience Assessment** - Estimates opponent negotiation experience
     from vocabulary sophistication, technique recognition, and response
     complexity.

  4. **Trigger Identification** - Detects psychological hot buttons from
     response patterns that indicate heightened emotional reactions.

  5. **Motivation Analysis** - Infers underlying motivations driving the
     opponent's negotiation behavior from their stated positions and
     emotional responses.

  ## Profile Accumulation

  Profiles are accumulated across rounds via `update_opponent_assessment/2`.
  Each call merges new observations into the existing profile, enabling
  the system to refine its assessment as more behavioral data is collected.
  """

  @type stress_level :: :low | :moderate | :high | :very_high
  @type decision_style :: :analytical | :intuitive | :consensus_seeking | :decisive
  @type experience_level :: :novice | :intermediate | :experienced | :expert

  @type profile :: %{
          stress_level: stress_level(),
          decision_making_style: decision_style(),
          negotiation_experience: experience_level(),
          hot_buttons: [String.t()],
          motivation_factors: [String.t()]
        }

  # Stress indicators
  @high_stress_words ~w(impossible unacceptable outrageous ridiculous absurd threatening immediately now)
  @moderate_stress_words ~w(concerned worried frustrated difficult challenging pressed urgent)
  @calm_indicators ~w(reasonable understand appreciate consider fair thoughtful balanced)

  # Decision style indicators
  @analytical_indicators ~w(data analysis evidence percentage statistics compare benchmark evaluate research)
  @intuitive_indicators ~w(feel sense believe think gut impression seems appears)
  @consensus_indicators ~w(team discuss everyone stakeholders board committee consult)
  @decisive_indicators ~w(decided final done settled concluded determined confirmed)

  # Experience indicators
  @expert_vocabulary ~w(BATNA ZOPA anchoring asymmetric leverage counterparty concession)
  @experienced_vocabulary ~w(negotiate leverage position interest framework stakeholder)
  @novice_indicators ~w(not sure maybe perhaps hopefully guess try)

  # Trigger patterns
  @fairness_triggers ~w(unfair biased one-sided inequitable unjust disproportionate)
  @status_triggers ~w(disrespect ignore dismiss belittle undermine authority position)
  @time_triggers ~w(rushing deadline pressure hurry immediately waste time)
  @financial_triggers ~w(expensive costly overpriced budget loss money)
  @trust_triggers ~w(trust distrust deceive mislead dishonest breach promise)

  # Motivation patterns
  @financial_motivation ~w(profit revenue savings cost price budget ROI margin)
  @relationship_motivation ~w(partnership long-term relationship trust rapport alliance)
  @reputation_motivation ~w(reputation brand image credibility prestige recognition)
  @efficiency_motivation ~w(fast efficient quick streamline optimize speed productivity)
  @security_motivation ~w(guarantee assurance protection secure stable certainty risk)

  @doc """
  Updates the opponent's psychological profile based on a new response.

  Merges fresh behavioral analysis from the latest response into the
  existing profile. Each dimension is re-evaluated independently using
  the response text and metadata.

  ## Parameters

    * `current_profile` - Existing profile map (can be empty `%{}` for first assessment)
    * `response` - Map representing the opponent's latest response:
      * `"text"` or `"counter_offer"` - Response text content
      * `"mood_change"` - Mood shift indicator
      * `"relationship_impact"` - Numeric relationship change
      * Any additional response metadata

  ## Returns

  Updated profile map with all five behavioral dimensions.
  """
  @spec update_opponent_assessment(map(), map()) :: profile()
  def update_opponent_assessment(current_profile, response) do
    response = response || %{}
    text = extract_response_text(response)

    Map.merge(current_profile, %{
      stress_level: detect_stress_level(text, response),
      decision_making_style: analyze_decision_style(text, response),
      negotiation_experience: assess_experience(text, response),
      hot_buttons: identify_triggers(text, current_profile),
      motivation_factors: analyze_motivations(text, current_profile)
    })
  end

  @doc """
  Detects the opponent's current stress level from response patterns.

  Analyzes exclamation density, negative sentiment markers, response
  length, and urgency language to classify stress into four levels.
  """
  @spec detect_stress_level(String.t(), map()) :: stress_level()
  def detect_stress_level(text, response \\ %{}) do
    lower = String.downcase(text)
    word_count = max(length(String.split(text, ~r/\s+/)), 1)

    high_count = count_markers(lower, @high_stress_words)
    moderate_count = count_markers(lower, @moderate_stress_words)
    calm_count = count_markers(lower, @calm_indicators)

    # Exclamation density as stress proxy
    exclamation_count = text |> String.graphemes() |> Enum.count(&(&1 == "!"))
    exclamation_density = exclamation_count / word_count

    # Mood from response metadata amplifies stress detection
    mood = Map.get(response, "mood_change") || Map.get(response, :mood_change)

    mood_modifier =
      case mood do
        :frustrated -> 3
        "frustrated" -> 3
        :negative -> 2
        "negative" -> 2
        :neutral -> 0
        :positive -> -2
        "positive" -> -2
        _ -> 0
      end

    # Short, curt responses indicate stress
    brevity_modifier = if word_count < 5, do: 1, else: 0

    stress_score =
      high_count * 3 + moderate_count * 2 - calm_count * 2 +
        round(exclamation_density * 10) + mood_modifier + brevity_modifier

    cond do
      stress_score >= 8 -> :very_high
      stress_score >= 4 -> :high
      stress_score >= 1 -> :moderate
      true -> :low
    end
  end

  @doc """
  Analyzes the opponent's decision-making style from response patterns.

  Classifies into `:analytical`, `:intuitive`, `:consensus_seeking`, or `:decisive`
  based on vocabulary and response structure.
  """
  @spec analyze_decision_style(String.t(), map()) :: decision_style()
  def analyze_decision_style(text, _response \\ %{}) do
    lower = String.downcase(text)

    scores = %{
      analytical: count_markers(lower, @analytical_indicators),
      intuitive: count_markers(lower, @intuitive_indicators),
      consensus_seeking: count_markers(lower, @consensus_indicators),
      decisive: count_markers(lower, @decisive_indicators)
    }

    {style, max_score} = Enum.max_by(scores, fn {_k, v} -> v end)

    if max_score == 0 do
      # Fall back to response length heuristic
      word_count = length(String.split(text, ~r/\s+/))

      cond do
        word_count > 50 -> :analytical
        word_count < 10 -> :decisive
        true -> :intuitive
      end
    else
      style
    end
  end

  @doc """
  Assesses the opponent's negotiation experience level from vocabulary
  and communication sophistication.
  """
  @spec assess_experience(String.t(), map()) :: experience_level()
  def assess_experience(text, _response \\ %{}) do
    lower = String.downcase(text)

    expert_count = count_markers(lower, @expert_vocabulary)
    experienced_count = count_markers(lower, @experienced_vocabulary)
    novice_count = count_markers(lower, @novice_indicators)

    cond do
      expert_count >= 2 -> :expert
      expert_count >= 1 or experienced_count >= 3 -> :experienced
      novice_count >= 2 -> :novice
      experienced_count >= 1 -> :intermediate
      true -> :intermediate
    end
  end

  @doc """
  Identifies psychological hot buttons from response patterns.

  Detects trigger categories that provoke heightened emotional reactions
  in the opponent. Results accumulate across rounds via the current profile.
  """
  @spec identify_triggers(String.t(), map()) :: [String.t()]
  def identify_triggers(text, current_profile \\ %{}) do
    lower = String.downcase(text)
    existing = Map.get(current_profile, :hot_buttons, [])

    trigger_categories = [
      {"fairness concerns", @fairness_triggers},
      {"status threats", @status_triggers},
      {"time pressure", @time_triggers},
      {"financial loss", @financial_triggers},
      {"trust issues", @trust_triggers}
    ]

    new_triggers =
      trigger_categories
      |> Enum.filter(fn {_category, markers} ->
        count_markers(lower, markers) >= 1
      end)
      |> Enum.map(fn {category, _} -> category end)

    (existing ++ new_triggers)
    |> Enum.uniq()
    |> Enum.take(5)
  end

  @doc """
  Analyzes the opponent's underlying motivations from language patterns.

  Detects motivation categories that drive the opponent's negotiation
  behavior. Results accumulate across rounds via the current profile.
  """
  @spec analyze_motivations(String.t(), map()) :: [String.t()]
  def analyze_motivations(text, current_profile \\ %{}) do
    lower = String.downcase(text)
    existing = Map.get(current_profile, :motivation_factors, [])

    motivation_categories = [
      {"financial gain", @financial_motivation},
      {"relationship preservation", @relationship_motivation},
      {"reputation", @reputation_motivation},
      {"efficiency", @efficiency_motivation},
      {"security and stability", @security_motivation}
    ]

    new_motivations =
      motivation_categories
      |> Enum.filter(fn {_category, markers} ->
        count_markers(lower, markers) >= 1
      end)
      |> Enum.map(fn {category, _} -> category end)

    (existing ++ new_motivations)
    |> Enum.uniq()
    |> Enum.take(4)
  end

  # Private helpers

  defp extract_response_text(response) when is_map(response) do
    text = Map.get(response, "text", "")
    counter = Map.get(response, "counter_offer", %{})

    counter_text =
      case counter do
        %{"primary_offer" => offer} -> offer
        %{"rationale" => rationale} -> rationale
        _ when is_binary(counter) -> counter
        _ -> ""
      end

    "#{text} #{counter_text}"
  end

  defp extract_response_text(_), do: ""

  defp count_markers(text, markers) do
    Enum.count(markers, fn marker ->
      String.contains?(text, String.downcase(marker))
    end)
  end
end

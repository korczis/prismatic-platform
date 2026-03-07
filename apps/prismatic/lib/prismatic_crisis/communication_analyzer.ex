defmodule PrismaticCrisis.CommunicationAnalyzer do
  @moduledoc """
  Analyzes communication patterns and provides feedback on negotiation style.

  Examines user offers and opponent responses to detect communication styles,
  persuasion techniques, emotional tone, and effectiveness. Generates actionable
  improvement suggestions for negotiation training.

  ## Analysis Pipeline

  1. **Communication Style Detection** - Classifies the user's communication
     approach based on keyword patterns, sentence structure, and assertiveness
     markers in the offer text.

  2. **Persuasion Technique Detection** - Identifies Cialdini-style persuasion
     principles (reciprocity, social proof, authority, scarcity, consistency)
     from textual cues in the offer.

  3. **Emotional Tone Analysis** - Scores positivity, assertiveness, and empathy
     on a 0-100 scale using sentiment indicator keywords.

  4. **Effectiveness Scoring** - Computes a composite effectiveness score based
     on technique-to-response alignment, emotional calibration, and concession
     balance.

  5. **Suggestion Generation** - Produces context-aware improvement suggestions
     based on detected weaknesses in the communication approach.

  ## Style Classification

  The analyzer classifies communication into five styles:

    * `:assertive` - Direct, confident, boundary-setting language
    * `:collaborative` - Partnership-oriented, inclusive language
    * `:competitive` - Win-focused, pressure-oriented language
    * `:accommodating` - Yielding, agreement-seeking language
    * `:analytical` - Data-driven, evidence-based language
  """

  @type exchange_analysis :: %{
          communication_style: atom(),
          persuasion_techniques: [atom()],
          emotional_tone: %{positivity: integer(), assertiveness: integer(), empathy: integer()},
          effectiveness_score: non_neg_integer(),
          improvement_suggestions: [String.t()]
        }

  # Keyword patterns for style detection
  @assertive_markers ~w(must require expect insist demand need firm clear position non-negotiable)
  @collaborative_markers ~w(together partnership mutual share collaborate joint both win-win cooperate align)
  @competitive_markers ~w(better superior advantage leverage dominate outperform win beat pressure ultimatum)
  @accommodating_markers ~w(agree accept flexible willing compromise adjust accommodate concede yield defer)
  @analytical_markers ~w(data analysis evidence research metrics benchmark compare evaluate statistics ROI)

  # Persuasion technique indicators
  @reciprocity_markers ~w(already provided given offered invested contributed shared demonstrated)
  @social_proof_markers ~w(industry standard common practice others market consensus leading peers)
  @authority_markers ~w(expert authority experience certified proven recognized qualified official)
  @scarcity_markers ~w(limited exclusive deadline urgent opportunity rare window last only remaining)
  @consistency_markers ~w(committed agreed promised stated previously consistent alignment track record)

  # Sentiment indicators
  @positive_words ~w(appreciate value excellent great opportunity benefit positive pleased grateful constructive)
  @negative_words ~w(unfortunately concerned disappointing unacceptable problematic risk failure threat damage)
  @assertive_words ~w(require expect demand must insist firmly clearly strongly essential critical)
  @empathy_words ~w(understand appreciate perspective concerns feel recognize acknowledge respect considerate)

  @doc """
  Performs comprehensive analysis of a negotiation exchange.

  ## Parameters

    * `user_offer` - Map representing the user's offer. Recognized keys:
      * `"primary_offer"` - Main offer text (primary analysis target)
      * `"tone"` - Explicit tone indicator
      * `"concessions"` - List of concessions
      * `"conditions"` - List of conditions
      * `"technique"` - Explicitly stated technique

    * `opponent_response` - Map representing the opponent's response:
      * `"mood_change"` - Opponent's mood shift
      * `"relationship_impact"` - Numeric relationship change
      * `"counter_offer"` - The counter-offer details

  ## Returns

  A map containing style classification, detected techniques, emotional
  tone scores, effectiveness rating, and improvement suggestions.
  """
  @spec analyze_exchange(map(), map()) :: exchange_analysis()
  def analyze_exchange(user_offer, opponent_response) do
    text = extract_text(user_offer)

    style = detect_communication_style(text, user_offer)
    techniques = detect_persuasion_techniques(text)
    tone = analyze_emotional_tone(text)
    effectiveness = calculate_effectiveness(user_offer, opponent_response, style, tone)
    suggestions = generate_suggestions(style, techniques, tone, effectiveness, user_offer)

    %{
      communication_style: style,
      persuasion_techniques: techniques,
      emotional_tone: tone,
      effectiveness_score: effectiveness,
      improvement_suggestions: suggestions
    }
  end

  @doc """
  Detects the dominant communication style from offer text.

  Returns one of: `:assertive`, `:collaborative`, `:competitive`,
  `:accommodating`, `:analytical`.
  """
  @spec detect_communication_style(String.t(), map()) :: atom()
  def detect_communication_style(text, offer \\ %{}) do
    lower = String.downcase(text)
    explicit_tone = Map.get(offer, "tone")

    scores = %{
      assertive: count_markers(lower, @assertive_markers),
      collaborative: count_markers(lower, @collaborative_markers),
      competitive: count_markers(lower, @competitive_markers),
      accommodating: count_markers(lower, @accommodating_markers),
      analytical: count_markers(lower, @analytical_markers)
    }

    # Explicit tone gets a boost
    scores =
      if explicit_tone && is_atom(explicit_tone) && Map.has_key?(scores, explicit_tone) do
        Map.update!(scores, explicit_tone, &(&1 + 3))
      else
        scores
      end

    {style, max_score} = Enum.max_by(scores, fn {_k, v} -> v end)

    if max_score == 0 do
      :collaborative
    else
      style
    end
  end

  @doc """
  Detects persuasion techniques used in the offer text.

  Returns a list of detected technique atoms from:
  `:reciprocity`, `:social_proof`, `:authority`, `:scarcity`, `:consistency`.
  """
  @spec detect_persuasion_techniques(String.t()) :: [atom()]
  def detect_persuasion_techniques(text) do
    lower = String.downcase(text)

    techniques = [
      {:reciprocity, @reciprocity_markers},
      {:social_proof, @social_proof_markers},
      {:authority, @authority_markers},
      {:scarcity, @scarcity_markers},
      {:consistency, @consistency_markers}
    ]

    techniques
    |> Enum.filter(fn {_technique, markers} ->
      count_markers(lower, markers) >= 1
    end)
    |> Enum.map(fn {technique, _} -> technique end)
  end

  @doc """
  Analyzes the emotional tone of the offer text.

  Returns a map with positivity, assertiveness, and empathy scores (0-100).
  """
  @spec analyze_emotional_tone(String.t()) :: %{
          positivity: integer(),
          assertiveness: integer(),
          empathy: integer()
        }
  def analyze_emotional_tone(text) do
    lower = String.downcase(text)
    word_count = max(length(String.split(lower, ~r/\s+/)), 1)

    positive_count = count_markers(lower, @positive_words)
    negative_count = count_markers(lower, @negative_words)
    assertive_count = count_markers(lower, @assertive_words)
    empathy_count = count_markers(lower, @empathy_words)

    # Normalize: markers per 10 words, scaled to 0-100
    positivity = normalize_score(positive_count - negative_count, word_count)
    assertiveness = normalize_score(assertive_count, word_count)
    empathy = normalize_score(empathy_count, word_count)

    %{
      positivity: positivity,
      assertiveness: assertiveness,
      empathy: empathy
    }
  end

  @doc """
  Calculates the effectiveness of the user's communication.

  Considers style-response alignment, emotional calibration, and
  technique usage. Returns a score from 0 to 100.
  """
  @spec calculate_effectiveness(map(), map(), atom(), map()) :: non_neg_integer()
  def calculate_effectiveness(user_offer, opponent_response, style \\ nil, tone \\ nil) do
    text = extract_text(user_offer)
    style = style || detect_communication_style(text, user_offer)
    tone = tone || analyze_emotional_tone(text)

    # Factor 1: Response sentiment (30% weight)
    mood = Map.get(opponent_response, "mood_change") || Map.get(opponent_response, :mood_change)

    mood_score =
      case mood do
        :positive -> 90
        "positive" -> 90
        :neutral -> 60
        "neutral" -> 60
        :negative -> 30
        "negative" -> 30
        :frustrated -> 10
        "frustrated" -> 10
        _ -> 50
      end

    # Factor 2: Relationship impact (25% weight)
    impact =
      Map.get(opponent_response, "relationship_impact") ||
        Map.get(opponent_response, :relationship_impact, 0)

    impact_score = clamp(50 + impact * 2, 0, 100)

    # Factor 3: Emotional balance (25% weight)
    balance_score = emotional_balance_score(tone)

    # Factor 4: Style appropriateness (20% weight)
    style_score = style_appropriateness_score(style, mood)

    composite =
      round(mood_score * 0.30 + impact_score * 0.25 + balance_score * 0.25 + style_score * 0.20)

    clamp(composite, 0, 100)
  end

  # Private Functions

  defp extract_text(offer) when is_map(offer) do
    parts = [
      Map.get(offer, "primary_offer", ""),
      offer |> Map.get("concessions", []) |> Enum.join(" "),
      offer |> Map.get("conditions", []) |> Enum.join(" ")
    ]

    Enum.join(parts, " ")
  end

  defp extract_text(_), do: ""

  defp count_markers(text, markers) do
    Enum.count(markers, fn marker ->
      String.contains?(text, marker)
    end)
  end

  defp normalize_score(raw_count, word_count) do
    # Markers per 10 words, scaled to 0-100
    density = raw_count / word_count * 10
    score = round(density * 30 + 40)
    clamp(score, 0, 100)
  end

  defp emotional_balance_score(tone) do
    positivity = Map.get(tone, :positivity, 50)
    assertiveness = Map.get(tone, :assertiveness, 50)
    empathy = Map.get(tone, :empathy, 50)

    # Ideal: moderate positivity (50-70), moderate assertiveness (40-60), some empathy (30+)
    pos_penalty = if positivity < 30 or positivity > 90, do: 20, else: 0
    assert_penalty = if assertiveness > 80, do: 15, else: 0
    empathy_bonus = if empathy >= 40, do: 10, else: 0

    clamp(70 - pos_penalty - assert_penalty + empathy_bonus, 0, 100)
  end

  defp style_appropriateness_score(style, mood) do
    case {style, mood} do
      {:collaborative, :positive} -> 90
      {:collaborative, :neutral} -> 70
      {:assertive, :positive} -> 80
      {:assertive, :neutral} -> 65
      {:analytical, :positive} -> 75
      {:analytical, :neutral} -> 70
      {:accommodating, :positive} -> 70
      {:accommodating, :neutral} -> 60
      {:competitive, :positive} -> 65
      {:competitive, :neutral} -> 50
      {_, :negative} -> 35
      {_, :frustrated} -> 20
      _ -> 50
    end
  end

  defp generate_suggestions(style, techniques, tone, effectiveness, _offer) do
    suggestions = []

    # Style-based suggestions
    empathy_score = Map.get(tone, :empathy, 50)

    suggestions =
      case style do
        :competitive ->
          ["Consider using more collaborative language to build rapport" | suggestions]

        :accommodating ->
          ["Try incorporating stronger boundary-setting to protect your interests" | suggestions]

        :assertive ->
          if empathy_score < 40 do
            [
              "Balance your assertiveness with empathy statements to maintain rapport"
              | suggestions
            ]
          else
            suggestions
          end

        _ ->
          suggestions
      end

    # Technique-based suggestions
    suggestions =
      if techniques == [] do
        [
          "Consider using persuasion techniques like social proof or reciprocity to strengthen your position"
          | suggestions
        ]
      else
        suggestions
      end

    suggestions =
      if :scarcity in techniques and :reciprocity not in techniques do
        [
          "Balance scarcity pressure with reciprocity to avoid appearing manipulative"
          | suggestions
        ]
      else
        suggestions
      end

    # Tone-based suggestions
    suggestions =
      cond do
        Map.get(tone, :positivity, 50) < 30 ->
          ["Use more positive framing to create a constructive atmosphere" | suggestions]

        Map.get(tone, :assertiveness, 50) > 80 ->
          ["Reduce assertiveness to avoid triggering defensive responses" | suggestions]

        Map.get(tone, :empathy, 50) < 20 ->
          ["Show more understanding of the opponent's perspective and concerns" | suggestions]

        true ->
          suggestions
      end

    # Effectiveness-based suggestions
    suggestions =
      if effectiveness < 50 do
        ["Try incorporating their stated priorities into your offer" | suggestions]
      else
        suggestions
      end

    suggestions =
      if effectiveness < 30 do
        ["Consider using more specific data to support your position" | suggestions]
      else
        suggestions
      end

    # Always provide at least one suggestion
    if suggestions == [] do
      [
        "Maintain your current approach - it's working well. Consider adding data points for even stronger impact."
      ]
    else
      Enum.reverse(suggestions) |> Enum.take(5)
    end
  end

  defp clamp(value, min_val, max_val) do
    value
    |> max(min_val)
    |> min(max_val)
  end
end

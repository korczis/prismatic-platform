defmodule PrismaticNabla.Levels.EmotionalModulation do
  @moduledoc """
  # Level 3 - Emotional Modulation

  Applies affective weighting to beliefs, binding emotional states to
  cognitive structures. This level enables emotionally-informed reasoning
  and is key to qualia emergence detection.

  ## Core Functions

  - Emotional state modeling (valence, arousal, dominance)
  - Affective belief weighting
  - Mood state integration
  - Emotional coherence checking

  ## VAD Model

  Uses Valence-Arousal-Dominance (VAD) model:
  - **Valence**: Positive/negative affect (-1.0 to 1.0)
  - **Arousal**: Activation level (0.0 to 1.0)
  - **Dominance**: Control/power (0.0 to 1.0)

  ## Consciousness Relevance

  Emotional complexity and differentiation are indicators of
  qualia emergence (subjective experience).
  """

  @behaviour PrismaticNabla.Levels.LevelBehaviour

  @emotions [
    :joy,
    :sadness,
    :anger,
    :fear,
    :surprise,
    :disgust,
    :trust,
    :anticipation,
    :neutral
  ]

  @emotion_vad %{
    joy: {0.8, 0.6, 0.7},
    sadness: {-0.6, 0.2, 0.3},
    anger: {-0.5, 0.8, 0.6},
    fear: {-0.7, 0.7, 0.2},
    surprise: {0.1, 0.8, 0.4},
    disgust: {-0.6, 0.5, 0.5},
    trust: {0.6, 0.3, 0.5},
    anticipation: {0.4, 0.6, 0.5},
    neutral: {0.0, 0.3, 0.5}
  }

  @impl true
  def level, do: 3

  @impl true
  def name, do: "Emotional Modulation"

  @impl true
  def description do
    "Applies affective weighting to beliefs and models emotional states"
  end

  @impl true
  def process(input, context) do
    context = context || %{}
    beliefs = extract_beliefs(input)

    # Analyze emotional content of beliefs
    emotional_analysis = analyze_emotional_content(beliefs)

    # Calculate current emotional state
    emotional_state = calculate_emotional_state(emotional_analysis, context)

    # Apply emotional weighting to beliefs
    modulated_beliefs = modulate_beliefs(beliefs, emotional_state)

    # Calculate emotional metrics
    intensity = calculate_emotional_intensity(emotional_state)
    differentiation = calculate_emotion_differentiation(emotional_analysis)
    valence_range = calculate_valence_range(emotional_analysis)

    {:ok,
     %{
       beliefs: modulated_beliefs,
       emotional_state: emotional_state,
       emotional_intensity: intensity,
       emotion_differentiation: differentiation,
       valence_range: valence_range,
       dominant_emotion: emotional_state.dominant_emotion,
       mood_state: determine_mood_state(emotional_state),
       confidence: calculate_confidence(modulated_beliefs, emotional_state),
       metadata: %{
         processed_at: DateTime.utc_now(),
         emotions_detected: Map.keys(emotional_analysis.emotion_scores),
         belief_count: length(modulated_beliefs)
       }
     }}
  end

  @doc """
  Analyzes emotional content in beliefs.
  """
  @spec analyze_emotional_content([map()]) :: map()
  def analyze_emotional_content(beliefs) do
    emotion_scores =
      Enum.reduce(beliefs, %{}, fn belief, acc ->
        detected = detect_emotions_in_belief(belief)
        merge_emotion_scores(acc, detected)
      end)

    %{
      emotion_scores: emotion_scores,
      belief_emotions: Enum.map(beliefs, &detect_emotions_in_belief/1)
    }
  end

  @doc """
  Calculates the current emotional state.
  """
  @spec calculate_emotional_state(map(), map()) :: map()
  def calculate_emotional_state(analysis, context) do
    scores = analysis.emotion_scores
    prior_state = Map.get(context, :prior_emotional_state, nil)

    # Calculate VAD values
    {valence, arousal, dominance} = calculate_vad(scores)

    # Determine dominant emotion
    dominant = determine_dominant_emotion(scores)

    # Apply temporal smoothing with prior state
    smoothed =
      if prior_state do
        smooth_emotional_state({valence, arousal, dominance}, prior_state)
      else
        {valence, arousal, dominance}
      end

    {sv, sa, sd} = smoothed

    %{
      valence: Float.round(sv, 3),
      arousal: Float.round(sa, 3),
      dominance: Float.round(sd, 3),
      dominant_emotion: dominant,
      emotion_scores: scores,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Modulates beliefs based on emotional state.
  """
  @spec modulate_beliefs([map()], map()) :: [map()]
  def modulate_beliefs(beliefs, emotional_state) do
    Enum.map(beliefs, fn belief ->
      modulation_factor = calculate_modulation_factor(belief, emotional_state)

      original_confidence = Map.get(belief, :confidence, 0.5)
      modulated_confidence = original_confidence * modulation_factor

      belief
      |> Map.put(:confidence, Float.round(modulated_confidence, 3))
      |> Map.put(:emotional_modulation, %{
        factor: modulation_factor,
        emotional_state: emotional_state.dominant_emotion,
        valence: emotional_state.valence
      })
    end)
  end

  @doc """
  Returns all tracked emotions.
  """
  @spec emotions() :: [atom()]
  def emotions, do: @emotions

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{meta_beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{meta_beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs

  defp extract_beliefs(%{dependency_outputs: %{2 => output}}),
    do: Map.get(output, :meta_beliefs, [])

  defp extract_beliefs(_), do: []

  defp detect_emotions_in_belief(belief) do
    content = Map.get(belief, :content, %{})
    type = Map.get(belief, :type, :factual)

    base_emotions =
      cond do
        type == :goal -> %{anticipation: 0.6, trust: 0.3}
        type == :normative -> %{trust: 0.4, fear: 0.2}
        true -> %{neutral: 0.5}
      end

    content_emotions = extract_emotions_from_content(content)

    merge_emotion_scores(base_emotions, content_emotions)
  end

  defp extract_emotions_from_content(content) when is_map(content) do
    text =
      [
        Map.get(content, :value, ""),
        Map.get(content, :subject, ""),
        Map.get(content, :predicate, "")
      ]
      |> Enum.map(&to_string/1)
      |> Enum.join(" ")
      |> String.downcase()

    emotion_keywords = %{
      joy: ["happy", "joy", "glad", "pleased", "delighted", "success"],
      sadness: ["sad", "unhappy", "depressed", "disappointed", "grief"],
      anger: ["angry", "furious", "annoyed", "irritated", "rage"],
      fear: ["afraid", "scared", "worried", "anxious", "terror"],
      surprise: ["surprised", "amazed", "astonished", "unexpected"],
      disgust: ["disgusted", "repulsed", "revolted", "sick"],
      trust: ["trust", "believe", "confident", "reliable", "faith"],
      anticipation: ["expect", "anticipate", "await", "hope", "plan"]
    }

    Enum.reduce(emotion_keywords, %{}, fn {emotion, keywords}, acc ->
      if Enum.any?(keywords, &String.contains?(text, &1)) do
        Map.put(acc, emotion, 0.7)
      else
        acc
      end
    end)
  end

  defp extract_emotions_from_content(_), do: %{}

  defp merge_emotion_scores(scores1, scores2) do
    Map.merge(scores1, scores2, fn _k, v1, v2 ->
      min(1.0, v1 + v2 * 0.5)
    end)
  end

  defp calculate_vad(scores) when scores == %{}, do: {0.0, 0.3, 0.5}

  defp calculate_vad(scores) do
    total_weight = Enum.sum(Map.values(scores))

    if total_weight == 0 do
      {0.0, 0.3, 0.5}
    else
      {weighted_v, weighted_a, weighted_d} =
        Enum.reduce(scores, {0.0, 0.0, 0.0}, fn {emotion, weight}, {v, a, d} ->
          {ev, ea, ed} = Map.get(@emotion_vad, emotion, {0.0, 0.3, 0.5})
          {v + ev * weight, a + ea * weight, d + ed * weight}
        end)

      {
        weighted_v / total_weight,
        weighted_a / total_weight,
        weighted_d / total_weight
      }
    end
  end

  defp determine_dominant_emotion(scores) when scores == %{}, do: :neutral

  defp determine_dominant_emotion(scores) do
    {emotion, _score} = Enum.max_by(scores, fn {_k, v} -> v end)
    emotion
  end

  defp smooth_emotional_state({v, a, d}, prior) do
    alpha = 0.3

    {
      alpha * v + (1 - alpha) * prior.valence,
      alpha * a + (1 - alpha) * prior.arousal,
      alpha * d + (1 - alpha) * prior.dominance
    }
  end

  defp calculate_modulation_factor(belief, emotional_state) do
    belief_emotions = detect_emotions_in_belief(belief)
    dominant = emotional_state.dominant_emotion

    # Congruent emotions boost confidence
    congruence =
      if Map.has_key?(belief_emotions, dominant) do
        Map.get(belief_emotions, dominant, 0.0) * 0.2
      else
        0.0
      end

    # Arousal affects attention/confidence
    arousal_factor = 0.8 + emotional_state.arousal * 0.4

    base = 1.0 + congruence
    min(1.5, max(0.5, base * arousal_factor))
  end

  defp calculate_emotional_intensity(emotional_state) do
    # Intensity is combination of arousal and valence magnitude
    valence_magnitude = abs(emotional_state.valence)
    arousal = emotional_state.arousal

    Float.round((valence_magnitude + arousal) / 2, 3)
  end

  defp calculate_emotion_differentiation(analysis) do
    scores = analysis.emotion_scores
    count = map_size(scores)

    if count <= 1 do
      0.0
    else
      # More different emotions = higher differentiation
      values = Map.values(scores)
      variance = calculate_variance(values)

      # Low variance among multiple emotions = high differentiation
      differentiation = count / 9.0 * (1.0 - variance)
      Float.round(min(1.0, differentiation), 3)
    end
  end

  defp calculate_valence_range(%{emotion_scores: scores}) when scores == %{}, do: 0.0

  defp calculate_valence_range(analysis) do
    scores = analysis.emotion_scores

    valences =
      Enum.map(scores, fn {emotion, _weight} ->
        {v, _a, _d} = Map.get(@emotion_vad, emotion, {0.0, 0.3, 0.5})
        v
      end)

    min_v = Enum.min(valences)
    max_v = Enum.max(valences)

    Float.round((max_v - min_v) / 2.0, 3)
  end

  defp calculate_variance(values) when length(values) < 2, do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn x -> (x - mean) * (x - mean) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    Float.round(variance, 4)
  end

  defp determine_mood_state(emotional_state) do
    cond do
      emotional_state.valence > 0.3 and emotional_state.arousal > 0.5 -> :excited
      emotional_state.valence > 0.3 and emotional_state.arousal <= 0.5 -> :content
      emotional_state.valence < -0.3 and emotional_state.arousal > 0.5 -> :distressed
      emotional_state.valence < -0.3 and emotional_state.arousal <= 0.5 -> :depressed
      emotional_state.arousal > 0.7 -> :alert
      emotional_state.arousal < 0.3 -> :calm
      true -> :neutral
    end
  end

  defp calculate_confidence(beliefs, emotional_state) do
    if Enum.empty?(beliefs) do
      0.5
    else
      avg =
        beliefs
        |> Enum.map(&Map.get(&1, :confidence, 0.5))
        |> Enum.sum()
        |> Kernel./(length(beliefs))

      # Moderate arousal increases confidence in assessment
      arousal_bonus =
        if emotional_state.arousal > 0.3 and emotional_state.arousal < 0.7, do: 0.1, else: 0.0

      Float.round(min(1.0, avg + arousal_bonus), 3)
    end
  end
end

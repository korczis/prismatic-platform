defmodule PrismaticTraits.Emotional.AnxietyProneness do
  @moduledoc """
  Anxiety_proneness trait implementation representing a heightened sensitivity to stress and uncertainty.

  This trait reflects a tendency toward heightened vigilance and worry and influences an individual's response to stressful situations, often leading to overthinking or avoidance behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may temporarily alleviate anxiety by providing reassurance.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate feelings of anxiety, leading to withdrawal or heightened alertness.
      negative: 0.9,
      # Conflict can significantly increase anxiety, often resulting in avoidance or heightened emotional response.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low-stress environments can reduce anxiety levels, promoting calmness.
      low: 0.9,
      # Baseline
      moderate: 1.0,
      # High-stress environments can significantly increase anxiety, leading to difficulty in concentration.
      high: 1.3,
      # Unpredictability can greatly heighten anxiety, causing a focus on potential threats.
      unpredictable: 1.4
    },
    social_support: %{
      # Strong social support can mitigate anxiety by providing emotional reassurance.
      strong: 0.8,
      # Baseline
      moderate: 1.0,
      # Weak social support can increase feelings of isolation and anxiety.
      weak: 1.2,
      # Absence of social support can lead to heightened anxiety and feelings of vulnerability.
      absent: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :anxiety_proneness,
    base_strength: 70,
    description: """
    Anxiety Proneness represents a predisposition to experience anxiety in response to stress and uncertainty. 
    Individuals with this trait are often vigilant and may exhibit behaviors such as overthinking, avoidance, or heightened emotional responses. 
    This trait influences thinking patterns, such as focusing on potential threats and uncertainties, and can affect communication styles by promoting caution and heightened sensitivity to feedback.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.EmotionalStability,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Behavioral.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :threat_assessment,
      :decision_making,
      :social_interaction
    ],
    prompt_instructions: """
    Express anxiety_proneness by focusing on potential risks and uncertainties in scenarios.

    Specifically:
    - Use a cautious and vigilant tone
    - Choose words that emphasize uncertainty and caution
    - Frame discussions from a perspective of risk assessment
    - Express emotions with a focus on underlying worries and concerns
    - Approach interactions with an emphasis on understanding potential negative outcomes
    """,
    state: [
      vigilance: 0.8,
      worry: 0.7,
      avoidance_tendency: 0.6,
      emotional_response: 0.75,
      stress_threshold: 0.65
    ]

  @doc """
  Handles events that affect anxiety proneness and adjusts the emotional state accordingly.

  Processes different types of emotional events:
  - `:stressful_situation` - Increases vigilance and worry
  - `:supportive_interaction` - Decreases worry and emotional response
  - `:unpredictable_event` - Increases vigilance and emotional response
  - `:conflict_situation` - Increases avoidance tendency and worry

  ## Examples

      iex> initial_state = %PrismaticTraits.Emotional.AnxietyProneness{
      ...>   vigilance: 0.8,
      ...>   worry: 0.7,
      ...>   avoidance_tendency: 0.6,
      ...>   emotional_response: 0.75,
      ...>   stress_threshold: 0.65
      ...> }
      iex> PrismaticTraits.Emotional.AnxietyProneness.handle_event(initial_state, %{type: :stressful_situation})
      %PrismaticTraits.Emotional.AnxietyProneness{
        vigilance: 0.9,
        worry: 0.85,
        avoidance_tendency: 0.6,
        emotional_response: 0.75,
        stress_threshold: 0.65
      }

      iex> anxious_state = %PrismaticTraits.Emotional.AnxietyProneness{
      ...>   vigilance: 0.8,
      ...>   worry: 0.7,
      ...>   avoidance_tendency: 0.6,
      ...>   emotional_response: 0.75,
      ...>   stress_threshold: 0.65
      ...> }
      iex> result = PrismaticTraits.Emotional.AnxietyProneness.handle_event(anxious_state, %{type: :supportive_interaction})
      iex> result.vigilance
      0.8
      iex> Float.round(result.worry, 2)
      0.5
      iex> result.emotional_response
      0.6

      iex> calm_state = %PrismaticTraits.Emotional.AnxietyProneness{
      ...>   vigilance: 0.5,
      ...>   worry: 0.4,
      ...>   avoidance_tendency: 0.3,
      ...>   emotional_response: 0.4,
      ...>   stress_threshold: 0.5
      ...> }
      iex> PrismaticTraits.Emotional.AnxietyProneness.handle_event(calm_state, %{type: :unpredictable_event})
      %PrismaticTraits.Emotional.AnxietyProneness{
        vigilance: 0.7,
        worry: 0.4,
        avoidance_tendency: 0.3,
        emotional_response: 0.5,
        stress_threshold: 0.5
      }

  """
  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations typically increase vigilance and worry, as individuals focus on potential threats.
    %__MODULE__{
      state
      | vigilance: min(1.0, state.vigilance + 0.1),
        worry: min(1.0, state.worry + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions can decrease worry and emotional response, providing reassurance and calm.
    %__MODULE__{
      state
      | worry: max(0.3, state.worry - 0.2),
        emotional_response: max(0.3, state.emotional_response - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unpredictable_event}) do
    # Unpredictable events can increase vigilance and emotional response due to the uncertainty involved.
    %__MODULE__{
      state
      | vigilance: min(1.0, state.vigilance + 0.2),
        emotional_response: min(1.0, state.emotional_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations often increase avoidance tendency and worry as individuals may try to evade confrontation.
    %__MODULE__{
      state
      | avoidance_tendency: min(1.0, state.avoidance_tendency + 0.15),
        worry: min(1.0, state.worry + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """
  Generates context-aware prompt instructions based on current anxiety proneness levels.

  The instructions reflect the current state of vigilance and worry, providing
  guidance for expressing anxiety-driven behavior and emotional responses.

  ## Examples

      iex> high_anxiety_state = %PrismaticTraits.Emotional.AnxietyProneness{
      ...>   vigilance: 0.9,
      ...>   worry: 0.85,
      ...>   avoidance_tendency: 0.8,
      ...>   emotional_response: 0.9,
      ...>   stress_threshold: 0.4
      ...> }
      iex> instructions = PrismaticTraits.Emotional.AnxietyProneness.prompt_instructions(high_anxiety_state)
      iex> is_binary(instructions)
      true
      iex> String.contains?(instructions, "anxiety_proneness")
      true
      iex> String.contains?(instructions, "vigilance")
      true

  """
  @impl true
  def prompt_instructions(state) do
    vigilance = Map.get(state, :vigilance, 0.8)
    worry = Map.get(state, :worry, 0.7)

    """
    Express anxiety_proneness by highlighting vigilance and worry.

    Specifically:
    - Maintain a vigilant tone, emphasizing attentiveness to potential risks
    - Use language that reflects a high level of concern and caution
    - Frame narratives around the anticipation of challenges and uncertainties
    - Convey emotions with a focus on underlying anxiety and alertness
    - Approach dialogues with a perspective centered on risk mitigation and careful planning
    """
  end
end

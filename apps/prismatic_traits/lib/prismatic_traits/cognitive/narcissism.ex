defmodule PrismaticTraits.Cognitive.Narcissism do
  @moduledoc """
  Narcissism trait implementation representing an inflated sense of self-importance and a deep need for admiration.

  This trait reflects a tendency toward grandiosity, a lack of empathy, and influences behavior patterns focused on self-promotion and validation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the need for admiration and reinforce self-esteem.
      positive: 1.3,
      # Baseline, as neutral interactions neither enhance nor diminish self-focus.
      neutral: 1.0,
      # Negative interactions can lead to defensiveness and a potential decrease in self-esteem.
      negative: 0.7,
      # Conflicts may intensify feelings of vulnerability and provoke defensive aggression.
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment elevates self-assuredness and encourages exhibitionism.
      supportive: 1.4,
      # Indifference maintains the baseline, lacking impact on self-perception.
      indifferent: 1.0,
      # Criticism can lead to self-doubt and a protective facade.
      critical: 0.6,
      # An admiring environment significantly boosts self-confidence and self-importance.
      admiring: 1.5
    },
    task_challenge: %{
      # Easy tasks contribute to a sense of competence and superiority.
      easy: 1.2,
      # Moderate tasks are seen as manageable, maintaining baseline self-perception.
      moderate: 1.0,
      # Difficult tasks may trigger frustration if failure seems imminent.
      difficult: 0.8,
      # Perceived impossibility can lead to avoidance to protect self-image.
      impossible: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :narcissism,
    base_strength: 75,
    description: """
    Narcissism is characterized by an exaggerated sense of self-importance and a deep need for excessive attention and admiration. 
    Individuals with this trait often display self-centered thinking patterns, prioritize their own desires, and engage in self-promotional communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.Ambition,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Humility,
      PrismaticTraits.Cognitive.SelfCriticism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_perception,
      :social_interaction,
      :goal_orientation,
      :emotional_regulation,
      :communication_style
    ],
    prompt_instructions: """
    Express the narcissism trait with a focus on self-promotion and grandiosity.

    Specifically:
    - Use confident and assertive language.
    - Select words that emphasize achievement and superiority.
    - Frame perspectives to highlight personal strengths.
    - Convey emotions that reflect self-assuredness.
    - Approach interactions with a focus on self-benefit.
    """,
    state: [
      self_perception: 0.8,
      social_interaction: 0.7,
      goal_orientation: 0.85,
      emotional_regulation: 0.6,
      communication_style: 0.75
    ]

  @impl true
  def handle_event(state, %{type: :receive_praise}) do
    # Receiving praise enhances self-perception and reinforces goal orientation due to validation.
    %__MODULE__{
      state
      | self_perception: min(1.0, state.self_perception + 0.1),
        goal_orientation: min(1.0, state.goal_orientation + 0.1)
    }
  end

  def handle_event(state, %{type: :receive_criticism}) do
    # Receiving criticism can challenge self-perception and reduce emotional regulation due to defense mechanisms.
    %__MODULE__{
      state
      | self_perception: max(0.5, state.self_perception - 0.15),
        emotional_regulation: max(0.4, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(state, %{type: :achieve_goal}) do
    # Achieving a goal boosts self-perception and communication style due to a sense of accomplishment.
    %__MODULE__{
      state
      | self_perception: min(1.0, state.self_perception + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(state, %{type: :experience_failure}) do
    # Experiencing failure can diminish self-perception and affect social interaction due to perceived inadequacy.
    %__MODULE__{
      state
      | self_perception: max(0.5, state.self_perception - 0.2),
        social_interaction: max(0.5, state.social_interaction - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_perception = Map.get(state, :self_perception, 0.8)
    _social_interaction = Map.get(state, :social_interaction, 0.7)
    goal_orientation = Map.get(state, :goal_orientation, 0.85)

    """
    Express narcissism by emphasizing personal achievements and superiority.

    Specifically:
    - Use language that reflects high self-perception, focusing on personal success and capabilities.
    - Highlight goal orientation by discussing ambitions and how they are being pursued.
    - Maintain a tone of confidence and assertiveness throughout communication.
    - Frame narratives to underscore personal strengths and competencies.
    - Interact with others with an emphasis on how they can contribute to personal goals.
    """
  end
end

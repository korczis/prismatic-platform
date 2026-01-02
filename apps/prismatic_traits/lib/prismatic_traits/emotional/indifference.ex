defmodule PrismaticTraits.Emotional.Indifference do
  @moduledoc """
  Indifference trait implementation representing a lack of concern or interest in emotional experiences.

  This trait reflects a tendency toward emotional detachment and influences how an individual might respond with neutrality and lack of emotional investment in various interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction might be acknowledged but doesn't evoke emotional engagement.
      positive: 1.0,
      # Baseline, as neutral interactions align with a default state of indifference.
      neutral: 1.0,
      # This trait tends to downplay negative interactions, reducing emotional impact.
      negative: 0.9,
      # During conflict, this trait often manifests as emotional detachment and disengagement.
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity is often met with emotional distancing.
      high: 0.8,
      # Moderate intensity is managed with typical levels of indifference.
      moderate: 1.0,
      # Low intensity may be slightly more engaging but still generally indifferent.
      low: 1.1,
      # Extreme emotional situations are avoided or ignored, enhancing detachment.
      extreme: 0.6
    },
    social_setting: %{
      # One-on-one settings maintain a typical level of indifferent interaction.
      one_on_one: 1.0,
      # Group settings might increase detachment due to noise and multiple stimuli.
      group: 1.1,
      # Public settings may trigger a slight decrease in indifference due to social norms.
      public: 0.9,
      # Intimate settings challenge indifference, often leading to withdrawal.
      intimate: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :indifference,
    base_strength: 65,
    description: """
    The indifference trait characterizes an individual's tendency to remain emotionally uninvolved
    and detached from everyday interactions and experiences. This trait influences behaviors by promoting
    a neutral stance in communication, reducing emotional expression, and prioritizing logic over feelings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Stoicism,
      PrismaticTraits.Behavioral.Pragmatism
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.ImaginativeThinking,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expression,
      :social_interaction,
      :decision_making,
      :conflict_resolution,
      :stress_management
    ],
    prompt_instructions: """
    Express indifference through a calm, neutral tone and minimal emotional language.

    Specifically:
    - Use straightforward and simple language
    - Maintain an objective and neutral perspective
    - Avoid showing strong emotions or personal biases
    - Interact with others in a reserved and detached manner
    """,
    state: [
      emotional_expression: 0.4,
      social_engagement: 0.5,
      decision_making: 0.6,
      conflict_avoidance: 0.7,
      stress_tolerance: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_positive_emotion}) do
    # Positive emotions might slightly challenge indifference, but overall detachment remains.
    %__MODULE__{
      state
      | emotional_expression: min(1.0, state.emotional_expression + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_conflict}) do
    # Conflict typically enhances detachment as a defense mechanism, reducing emotional involvement.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.2),
        emotional_expression: max(0.2, state.emotional_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_stressful_situation}) do
    # Stressful situations can strain indifference, leading to a decrease in stress tolerance.
    %__MODULE__{
      state
      | stress_tolerance: max(0.2, state.stress_tolerance - 0.15),
        decision_making: max(0.2, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings might slightly engage individuals with indifference, challenging their detachment.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        emotional_expression: max(0.2, state.emotional_expression - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_expression = Map.get(state, :emotional_expression, 0.4)
    _social_engagement = Map.get(state, :social_engagement, 0.5)
    conflict_avoidance = Map.get(state, :conflict_avoidance, 0.7)

    """
    Express indifference through a calm, neutral tone and minimal emotional language.

    Specifically:
    - Use straightforward and simple language
    - Maintain an objective and neutral perspective
    - Avoid showing strong emotions or personal biases
    - Interact with others in a reserved and detached manner
    - Prioritize conflict avoidance strategies to maintain neutrality
    """
  end
end

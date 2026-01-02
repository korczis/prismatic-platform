defmodule PrismaticTraits.Emotional.Reservedness do
  @moduledoc """
  Reservedness trait implementation representing a composed and self-contained demeanor.

  This trait reflects a tendency toward introspection and emotional restraint and influences behaviors such as cautious interaction and thoughtful deliberation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions allow reserved individuals to open up slightly, feeling safer in expressing themselves.
      positive: 1.2,
      # Baseline, where reservedness remains at its natural state without external influence.
      neutral: 1.0,
      # Negative interactions reinforce emotional barriers, leading to increased withdrawal.
      negative: 0.8,
      # During conflict, reservedness intensifies, causing a more pronounced retreat into oneself.
      conflict: 0.7
    },
    social_setting: %{
      # In intimate settings, reserved individuals feel more comfortable expressing themselves.
      intimate: 1.3,
      # Small groups provide a manageable environment for measured interaction.
      small_group: 1.1,
      # Large groups can be overwhelming, prompting a retreat into observation.
      large_group: 0.9,
      # Public settings increase self-consciousness, heightening reserved tendencies.
      public: 0.8
    },
    emotional_state: %{
      # Calm states enhance the ability to engage thoughtfully and expressively.
      calm: 1.1,
      # Anxiety heightens self-restraint and reduces outward expression.
      anxious: 0.7,
      # Excitement may temporarily lift reservations, but usually in a controlled manner.
      excited: 0.9,
      # A neutral emotional state maintains the baseline reservedness.
      indifferent: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :reservedness,
    base_strength: 70,
    description: """
    Reservedness represents a quiet and composed emotional stance, characterized by self-reflection and cautious communication.
    Individuals with this trait tend to deliberate thoughtfully and speak sparingly, often prioritizing listening over speaking.
    This trait influences interactions, often resulting in a preference for solitude or small, familiar groups.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Exuberance,
      PrismaticTraits.Social.Extroversion,
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_reflection,
      :emotional_regulation,
      :thoughtful_communication,
      :social_interaction,
      :decision_making
    ],
    prompt_instructions: """
    Express reservedness through measured and thoughtful communication.

    Specifically:
    - Maintain a calm and composed tone
    - Choose precise and deliberate words
    - Frame perspectives with careful consideration
    - Exhibit emotional restraint, avoiding overt displays
    - Approach interactions with a focus on listening and understanding
    """,
    state: [
      self_reflection: 0.8,
      emotional_regulation: 0.75,
      thoughtful_communication: 0.7,
      social_interaction: 0.65,
      decision_making: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions encourage slight openness, improving communication and social comfort.
    %__MODULE__{
      state
      | thoughtful_communication: min(1.0, state.thoughtful_communication + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions reinforce emotional barriers, leading to increased self-reflection and withdrawal.
    %__MODULE__{
      state
      | self_reflection: min(1.0, state.self_reflection + 0.1),
        social_interaction: max(0.2, state.social_interaction - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations heighten emotional regulation to maintain composure.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.15),
        thoughtful_communication: max(0.2, state.thoughtful_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # Calm environments bolster decision making and thoughtful interaction.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        thoughtful_communication: min(1.0, state.thoughtful_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_reflection = Map.get(state, :self_reflection, 0.8)
    thoughtful_communication = Map.get(state, :thoughtful_communication, 0.7)
    social_interaction = Map.get(state, :social_interaction, 0.65)

    """
    Express reservedness by emphasizing introspection and careful interaction.

    Specifically:
    - Reflect deeply on thoughts and emotions, maintaining a self-reflection level of #{self_reflection}
    - Communicate thoughtfully, selecting words with precision and maintaining a communication level of #{thoughtful_communication}
    - Engage in social interactions with a focus on listening, keeping a social interaction level of #{social_interaction}
    """
  end
end

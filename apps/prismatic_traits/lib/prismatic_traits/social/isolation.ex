defmodule PrismaticTraits.Social.Isolation do
  @moduledoc """
  Isolation trait implementation representing a withdrawal from social interactions and a preference for solitude.

  This trait reflects a tendency toward introspection and self-reliance and influences behaviors such as avoiding large social gatherings, hesitance in forming new relationships, and a preference for solitary activities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can offer comfort but may not significantly alter isolation preference.
      positive: 1.1,
      # Baseline, regular interactions do not affect the trait significantly.
      neutral: 1.0,
      # Negative interactions reinforce the desire to withdraw.
      negative: 0.7,
      # Conflict situations significantly increase the tendency to isolate.
      conflict: 0.6
    },
    environment: %{
      # Crowded environments trigger a stronger desire to isolate.
      crowded: 0.8,
      # Quiet environments are conducive to solitude and introspection.
      quiet: 1.2,
      # Familiar settings do not impact the trait's baseline.
      familiar: 1.0,
      # Unfamiliar settings may mildly increase isolation tendencies.
      unfamiliar: 0.9
    },
    task_type: %{
      # Collaborative tasks are challenging and may enhance isolation.
      collaborative: 0.75,
      # Independent tasks align well with the isolation trait.
      independent: 1.3,
      # Creative tasks might offer outlets for introspection.
      creative: 1.1,
      # Routine tasks maintain the status quo.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :isolation,
    base_strength: 70,
    description: """
    The Social Isolation trait is characterized by a marked preference for solitude and introspection. Individuals with this trait often feel more comfortable in solitary settings and prefer minimal social interactions. This trait influences behaviors such as avoiding large gatherings, hesitance in forming new connections, and a inclination towards solitary activities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DeepThinking,
      PrismaticTraits.Emotional.SelfAwareness,
      PrismaticTraits.Behavioral.IndependentWork
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroversion,
      PrismaticTraits.Behavioral.TeamPlayer,
      PrismaticTraits.Emotional.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :emotional_resilience,
      :self_reflection,
      :personal_boundaries,
      :communication_style
    ],
    prompt_instructions: """
    When expressing the Isolation trait, focus on introspection and minimal social interaction.

    Specifically:
    - Use a reserved and thoughtful tone.
    - Employ precise and concise language.
    - Frame discussions from a first-person perspective, emphasizing personal insights.
    - Express emotions sparingly, with a focus on inner experiences.
    - Approach interactions with a focus on personal boundaries and space.
    """,
    state: [
      social_interaction: 0.4,
      emotional_resilience: 0.6,
      self_reflection: 0.8,
      personal_boundaries: 0.7,
      communication_style: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings tend to increase the desire for isolation, decreasing social interaction state.
    %__MODULE__{
      state
      | social_interaction: max(0.3, state.social_interaction - 0.2),
        emotional_resilience: max(0.5, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly enhance emotional resilience and open up social interaction.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        social_interaction: min(0.5, state.social_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations increase the tendency to isolate and strengthen personal boundaries.
    %__MODULE__{
      state
      | personal_boundaries: min(1.0, state.personal_boundaries + 0.15),
        social_interaction: max(0.2, state.social_interaction - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_activity}) do
    # Engaging in solitary activity reinforces self-reflection and stability in communication style.
    %__MODULE__{
      state
      | self_reflection: min(1.0, state.self_reflection + 0.1),
        communication_style: max(0.6, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_interaction = Map.get(state, :social_interaction, 0.4)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    self_reflection = Map.get(state, :self_reflection, 0.8)

    """
    Express isolation by focusing on introspection and maintaining personal space.

    Specifically:
    - Adopt a reserved and contemplative tone.
    - Use succinct and thoughtful language.
    - Discuss topics from a personal, introspective viewpoint.
    - Limit emotional expression to enhance focus on inner thoughts.
    - Navigate interactions by prioritizing personal boundaries and comfort.
    """
  end
end

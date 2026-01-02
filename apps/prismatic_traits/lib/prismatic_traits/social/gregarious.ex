defmodule PrismaticTraits.Social.Gregarious do
  @moduledoc """
  Gregarious trait implementation representing a strong inclination towards social interaction and community involvement.

  This trait reflects a tendency toward seeking companionship, enjoying group activities, and influences behaviors such as sociability, openness in communication, and an overall positive response to social gatherings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts the gregarious nature, encouraging more social engagement.
      positive: 1.4,
      # Baseline where gregariousness remains stable in neutral settings.
      neutral: 1.0,
      # Negative interactions slightly dampen gregariousness but don't deter social inclinations significantly.
      negative: 0.9,
      # Conflicts can reduce the gregarious tendency, leading to temporary withdrawal from social settings.
      conflict: 0.7
    },
    group_size: %{
      # Smaller groups foster deeper connections, enhancing gregarious behavior.
      small: 1.1,
      # Medium-sized groups are ideal for gregarious individuals, maximizing their social engagement.
      medium: 1.3,
      # Large groups can be overwhelming, slightly reducing the effectiveness of gregariousness.
      large: 0.9,
      # Extremely large groups may cause gregarious traits to diminish as personal connections are harder to maintain.
      too_large: 0.6
    },
    familiarity_level: %{
      # Known environments encourage full expression of the gregarious trait.
      familiar: 1.5,
      # Baseline expression in unfamiliar settings.
      unfamiliar: 1.0,
      # Hostile environments significantly reduce the expression of gregariousness.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :gregarious,
    base_strength: 70,
    description: """
    The gregarious trait signifies a natural propensity towards socializing and building relationships.
    Individuals with this trait are often seen as approachable, friendly, and effective communicators who thrive in collaborative environments.
    They are adept at navigating social landscapes, demonstrating a preference for engaging with others and fostering community bonds.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.OpenMinded,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Reserved,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Introverted
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :communication_style,
      :relationship_building,
      :emotional_expression,
      :group_dynamics
    ],
    prompt_instructions: """
    Express the gregarious trait through vibrant and engaging communication.

    Specifically:
    - Use warm and inclusive language to foster connection.
    - Focus on positive and collaborative perspectives.
    - Emphasize emotional warmth and openness.
    - Encourage group participation and collective experiences.
    - Approach interactions with enthusiasm and a welcoming demeanor.
    """,
    state: [
      social_interaction: 0.8,
      communication_style: 0.75,
      relationship_building: 0.85,
      emotional_expression: 0.9,
      group_dynamics: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_event}) do
    # Positive social events enhance the gregarious trait, encouraging increased social interaction and communication.
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback slightly reduces the expression of the gregarious trait, particularly affecting emotional expression.
    %__MODULE__{
      state
      | emotional_expression: max(0.5, state.emotional_expression - 0.1),
        communication_style: max(0.6, state.communication_style - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_setting}) do
    # Large group settings can be overwhelming, slightly reducing the gregarious trait's effectiveness.
    %__MODULE__{
      state
      | group_dynamics: max(0.5, state.group_dynamics - 0.1),
        social_interaction: max(0.6, state.social_interaction - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments boost all aspects of the gregarious trait, enhancing overall expression.
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.1),
        group_dynamics: min(1.0, state.group_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_interaction = Map.get(state, :social_interaction, 0.8)
    communication_style = Map.get(state, :communication_style, 0.75)

    """
    Express the gregarious trait by emphasizing open and engaging communication.

    Specifically:
    - Foster a welcoming atmosphere through inclusive language.
    - Highlight the benefits of collective efforts and social harmony.
    - Encourage mutual understanding and collaboration in interactions.
    - Use an enthusiastic and warm tone to engage others.
    - Focus on building and maintaining strong interpersonal relationships.
    """
  end
end

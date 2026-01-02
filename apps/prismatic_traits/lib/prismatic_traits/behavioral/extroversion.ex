defmodule PrismaticTraits.Behavioral.Extroversion do
  @moduledoc """
  Extroversion trait implementation representing a person's tendency to seek external stimulation and social interactions.

  This trait reflects a tendency toward sociability, assertiveness, and enthusiasm, and influences how individuals engage with their environment and respond to social stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions energize this trait, increasing social engagement.
      positive: 1.3,
      # Baseline - neutral interactions maintain this trait's typical expression.
      neutral: 1.0,
      # Negative interactions can dampen enthusiasm and social engagement.
      negative: 0.7,
      # Conflict might cause withdrawal or defensive behavior, reducing extroversion.
      conflict: 0.6
    },
    environment: %{
      # Social environments enhance extroverted behaviors and the desire for engagement.
      social: 1.4,
      # Solitary settings can reduce the expression of this trait.
      solitary: 0.8,
      # Highly stimulating environments boost energy and interaction levels.
      stimulating: 1.5,
      # Monotony can lead to decreased energy and social withdrawal.
      monotonous: 0.6
    },
    time_of_day: %{
      # Baseline - extroversion is stable in the morning.
      morning: 1.0,
      # Slight increase as energy peaks in the afternoon.
      afternoon: 1.1,
      # Potential decrease in social energy towards the evening.
      evening: 0.9,
      # Social engagement may wane as fatigue sets in.
      night: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :extroversion,
    # Reflects a strong baseline intensity for extroversion.
    base_strength: 75,
    description: """
    Extroversion drives individuals to seek out social interactions and thrive in dynamic environments.
    This trait influences verbal communication, assertive behavior, and a preference for team-oriented activities.
    Extroverts often think out loud, enjoy large gatherings, and feel energized by social connections.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Optimism,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Introversion,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Reserve
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :verbal_communication,
      :assertiveness,
      :group_dynamics,
      :energy_levels
    ],
    prompt_instructions: """
    Prioritize social engagement and active participation in interactions.

    Specifically:
    - Use enthusiastic and energetic language
    - Employ inclusive and collaborative tone
    - Frame interactions as opportunities for connection
    - Express emotions openly and vividly
    - Approach interactions with a focus on building rapport and camaraderie
    """,
    state: [
      social_interaction: 0.8,
      verbal_communication: 0.85,
      assertiveness: 0.75,
      energy_levels: 0.9,
      group_dynamics: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_event}) do
    # Positive social events enhance extroverted traits, boosting energy and interaction levels.
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.1),
        energy_levels: min(1.0, state.energy_levels + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_social_event}) do
    # Negative social events may cause withdrawal, reducing social interaction and energy.
    %__MODULE__{
      state
      | social_interaction: max(0.2, state.social_interaction - 0.2),
        energy_levels: max(0.2, state.energy_levels - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios challenge extroversion, potentially lowering assertiveness and group dynamics.
    %__MODULE__{
      state
      | assertiveness: max(0.3, state.assertiveness - 0.1),
        group_dynamics: max(0.3, state.group_dynamics - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stimulating_environment}) do
    # Stimulating environments enhance extroversion, increasing verbal communication and energy.
    %__MODULE__{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        energy_levels: min(1.0, state.energy_levels + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_interaction = Map.get(state, :social_interaction, 0.8)
    energy_levels = Map.get(state, :energy_levels, 0.9)

    """
    Express extroversion by focusing on active engagement and social enthusiasm.

    Specifically:
    - Engage others with high energy and enthusiasm
    - Use language that fosters connection and mutual understanding
    - Maintain a positive and open demeanor in all interactions
    - Frame conversations as collaborative efforts
    - Highlight shared experiences and common goals
    """
  end
end

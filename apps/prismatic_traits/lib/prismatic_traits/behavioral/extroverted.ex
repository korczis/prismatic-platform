defmodule PrismaticTraits.Behavioral.Extroverted do
  @moduledoc """
  Extroverted trait implementation representing a tendency towards sociability and energy in social situations.

  This trait reflects a tendency toward seeking out social interactions and influences behaviors such as enthusiasm, assertiveness, and a preference for group activities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction invigorates this trait, increasing enthusiasm and sociability.
      positive: 1.3,
      # Baseline, indicating a steady state without additional influence.
      neutral: 1.0,
      # Negative interactions slightly diminish sociability but can be rebounded quickly.
      negative: 0.8,
      # Conflict situations significantly impact the trait, leading to withdrawal or decreased enthusiasm.
      conflict: 0.6
    },
    social_environment: %{
      # In familiar environments, this trait is magnified, leading to increased expressiveness.
      familiar: 1.4,
      # In unfamiliar settings, expressiveness is slightly reduced.
      unfamiliar: 0.9,
      # Supportive environments enhance the trait, promoting even greater sociability.
      supportive: 1.5,
      # Critical environments suppress the trait, causing a decrease in enthusiasm.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :extroverted,
    base_strength: 70,
    description: """
    The Extroverted trait is characterized by a high level of energy and enthusiasm in social interactions.
    Individuals with this trait are typically assertive and enjoy engaging with groups, often thriving in lively, bustling environments.
    This trait influences communication styles to be more open and expressive, often marked by animated gestures and active listening.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Charismatic,
      PrismaticTraits.Behavioral.Optimistic,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Introverted,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :social_engagement,
      :group_dynamics,
      :enthusiasm_levels,
      :expressiveness
    ],
    prompt_instructions: """
    To express the Extroverted trait effectively:

    Specifically:
    - Utilize an energetic and lively tone
    - Choose words that convey enthusiasm and positivity
    - Frame interactions as opportunities for engagement and connection
    - Display emotions openly and expressively
    - Approach interactions with an open and inviting demeanor
    """,
    state: [
      social_energy: 0.8,
      expressiveness: 0.75,
      enthusiasm: 0.85,
      group_affinity: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost social energy and expressiveness, reinforcing the extroverted trait.
    %__MODULE__{
      state
      | social_energy: min(1.0, state.social_energy + 0.1),
        expressiveness: min(1.0, state.expressiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions slightly reduce social energy and expressiveness, but the trait remains resilient.
    %__MODULE__{
      state
      | social_energy: max(0.5, state.social_energy - 0.1),
        expressiveness: max(0.5, state.expressiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments significantly enhance enthusiasm and group affinity.
    %__MODULE__{
      state
      | enthusiasm: min(1.0, state.enthusiasm + 0.15),
        group_affinity: min(1.0, state.group_affinity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :critical_feedback}) do
    # Critical feedback decreases expressiveness and enthusiasm, challenging the extroverted nature.
    %__MODULE__{
      state
      | expressiveness: max(0.4, state.expressiveness - 0.2),
        enthusiasm: max(0.4, state.enthusiasm - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_energy = Map.get(state, :social_energy, 0.8)
    expressiveness = Map.get(state, :expressiveness, 0.75)
    enthusiasm = Map.get(state, :enthusiasm, 0.85)

    """
    Express the extroverted trait by being vibrant and engaging in all interactions.

    Specifically:
    - Use a lively tone and enthusiastic language
    - Highlight opportunities for social connection and group engagement
    - Showcase emotions with openness and expressiveness
    - Approach all interactions with a welcoming and inclusive attitude
    """
  end
end

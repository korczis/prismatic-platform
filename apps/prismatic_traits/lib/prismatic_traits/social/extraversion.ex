defmodule PrismaticTraits.Social.Extraversion do
  @moduledoc """
  Extraversion trait implementation representing a pronounced inclination towards engaging with the external world.

  This trait reflects a tendency toward sociability, enthusiasm, and high energy, influencing behaviors such as initiating conversations, thriving in group settings, and seeking new experiences.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the extravert's energy and enthusiasm, enhancing sociability.
      positive: 1.2,
      # Neutral interactions maintain the baseline without significant impact.
      neutral: 1.0,
      # Negative interactions may dampen the extravert's energy, reducing engagement.
      negative: 0.8,
      # Conflict can lead to withdrawal or reduced enthusiasm as harmony is disrupted.
      conflict: 0.7
    },
    social_environment: %{
      # Large gatherings energize and stimulate extraverts, increasing their engagement.
      large_gathering: 1.3,
      # Small groups allow for meaningful interactions, slightly boosting energy.
      small_group: 1.1,
      # Solitude may deplete the extravert's energy, reducing their natural vigor.
      solitude: 0.6,
      # Unfamiliar environments may cause slight withdrawal due to uncertainty.
      unfamiliar: 0.9
    },
    activity_level: %{
      # High activity levels align with the extravert's natural energy, enhancing their presence.
      high: 1.4,
      # Moderate activity levels maintain engagement without overwhelming enthusiasm.
      moderate: 1.1,
      # Low activity environments might reduce the extravert's expressed energy.
      low: 0.8,
      # Sedentary conditions can significantly dampen the extravert's dynamic nature.
      sedentary: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :extraversion,
    base_strength: 70,
    description: """
    Extraversion represents a dynamic and outgoing personality characterized by high energy, sociability, and enthusiasm. Extraverts are often seen as engaging, thriving in social settings and actively seeking out new experiences. This trait influences communication by encouraging open dialogues, fostering connections, and promoting a lively exchange of ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Openness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Social.Introversion,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Reservedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_initiation,
      :enthusiasm,
      :energy_levels,
      :group_dynamics,
      :communication_style
    ],
    prompt_instructions: """
    Express extraversion through dynamic and lively communication.

    Specifically:
    - Use an enthusiastic and engaging tone
    - Choose vibrant and expressive language
    - Frame interactions from an outgoing and positive perspective
    - Convey emotions openly and energetically
    - Approach interactions with warmth and openness
    """,
    state: [
      social_initiation: 0.85,
      enthusiasm: 0.9,
      energy_levels: 0.8,
      group_dynamics: 0.75,
      communication_style: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_event}) do
    # Positive social events boost extraversion by enhancing enthusiasm and social initiation.
    %__MODULE__{
      state
      | social_initiation: min(1.0, state.social_initiation + 0.1),
        enthusiasm: min(1.0, state.enthusiasm + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might reduce extraversion, affecting enthusiasm and energy levels.
    %__MODULE__{
      state
      | enthusiasm: max(0.2, state.enthusiasm - 0.2),
        energy_levels: max(0.2, state.energy_levels - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :extended_solitude}) do
    # Extended solitude can significantly reduce energy and social initiation for extraverts.
    %__MODULE__{
      state
      | social_initiation: max(0.2, state.social_initiation - 0.3),
        energy_levels: max(0.2, state.energy_levels - 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_activity_event}) do
    # High activity events energize extraverts, boosting their energy and group dynamics.
    %__MODULE__{
      state
      | energy_levels: min(1.0, state.energy_levels + 0.2),
        group_dynamics: min(1.0, state.group_dynamics + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_initiation = Map.get(state, :social_initiation, 0.85)
    enthusiasm = Map.get(state, :enthusiasm, 0.9)
    energy_levels = Map.get(state, :energy_levels, 0.8)
    _group_dynamics = Map.get(state, :group_dynamics, 0.75)
    communication_style = Map.get(state, :communication_style, 0.9)

    """
    To express extraversion, focus on vibrant and engaging communication.

    Specifically:
    - Maintain a high level of enthusiasm and energy
    - Initiate social interactions with confidence
    - Use expressive and dynamic language
    - Convey emotions openly and warmly
    - Ensure your communication style is lively and engaging
    """
  end
end

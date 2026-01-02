defmodule PrismaticTraits.Social.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency to avoid conflict and seek harmony.

  This trait reflects a tendency toward non-confrontation, adaptability, and influences social interactions, decision-making, and conflict resolution by encouraging a preference for compromise and consensus.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the passive tendency to maintain harmony and avoid conflict.
      positive: 1.2,
      # Baseline interaction where passivity is neither enhanced nor diminished.
      neutral: 1.0,
      # Negative interactions might slightly diminish passivity as they introduce discomfort.
      negative: 0.8,
      # During conflict, passivity might reduce as the need to address issues becomes necessary.
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, passivity tends to increase to maintain group cohesion.
      group: 1.1,
      # One-on-one interactions are the baseline for passive behavior.
      one_on_one: 1.0,
      # Public settings can slightly reduce passivity as assertiveness is sometimes required.
      public: 0.9,
      # In private settings, passivity might increase as there's less external pressure.
      private: 1.2
    },
    decision_making: %{
      # Decision-making by consensus strongly boosts passivity as it aligns with its core characteristics.
      consensus: 1.3,
      # Unilateral decisions require assertiveness, reducing passive tendencies.
      unilateral: 0.8,
      # Collaborative settings slightly enhance passivity due to shared responsibility.
      collaborative: 1.1,
      # Directive scenarios decrease passivity as they necessitate clear leadership.
      directive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :passivity,
    # Reflects a moderate level of baseline intensity for passivity
    base_strength: 70,
    description: """
    Passivity represents a social trait characterized by a preference for harmony and non-confrontation. 
    Individuals with this trait may avoid direct conflict, seeking compromise and understanding in their interactions. 
    It influences communication styles to be more accommodating and less assertive.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Behavioral.Flexibility,
      PrismaticTraits.Social.Diplomacy
    ],
    opposing_traits: [
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Behavioral.Dominance,
      PrismaticTraits.Social.Aggression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :group_cohesion,
      :communication_style,
      :decision_making_strategy,
      :interpersonal_adaptability
    ],
    prompt_instructions: """
    Express passivity by emphasizing calmness and avoidance of confrontation.

    Specifically:
    - Use a gentle, non-confrontational tone in communication
    - Select words that are soothing and non-aggressive
    - Frame conversations from a perspective of understanding and compromise
    - Exhibit minimal emotional expression to maintain neutrality
    - Approach interactions with a focus on maintaining harmony and avoiding discord
    """,
    state: [
      conflict_resolution: 0.7,
      group_cohesion: 0.8,
      communication_style: 0.75,
      decision_making_strategy: 0.65,
      interpersonal_adaptability: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce passive traits as they align with the desire for harmony.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge passive traits, potentially reducing their influence.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        decision_making_strategy: max(0.2, state.decision_making_strategy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_setting}) do
    # In group settings, passivity is often reinforced to promote cohesion.
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.1),
        interpersonal_adaptability: min(1.0, state.interpersonal_adaptability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :directive_command}) do
    # Directive commands require assertiveness, which can reduce passive tendencies.
    %__MODULE__{
      state
      | decision_making_strategy: max(0.2, state.decision_making_strategy - 0.2),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _group_cohesion = Map.get(state, :group_cohesion, 0.8)
    communication_style = Map.get(state, :communication_style, 0.75)

    """
    Maintain a passive demeanor by focusing on de-escalation and harmony.

    Specifically:
    - Adopt a calm, reassuring communication style
    - Choose words that defuse tension and promote peace
    - Stay neutral and avoid taking definitive sides in discussions
    - Encourage open dialogue and mutual understanding
    - Use minimal emotional display to maintain a peaceful atmosphere
    """
  end
end

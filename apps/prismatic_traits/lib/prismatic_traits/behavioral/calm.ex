defmodule PrismaticTraits.Behavioral.Calm do
  @moduledoc """
  Calm trait implementation representing a state of tranquility and equilibrium.

  This trait reflects a tendency toward maintaining composure and influences how an individual responds to stress, conflict, and unexpected situations with poise and serenity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce calm, fostering a relaxed and open state.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly unsettle, but the trait tempers extreme reactions.
      negative: 0.8,
      # Calm individuals may struggle with conflict, reducing their composure slightly.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # A quiet environment enhances calm, promoting reflection and peace.
      quiet: 1.3,
      # Baseline
      moderate_noise: 1.0,
      # Loud environments can disrupt calm, causing mild agitation.
      loud_noise: 0.7,
      # Chaotic environments significantly challenge this trait's stability.
      chaos: 0.6
    },
    stress_levels: %{
      # Low stress enhances calm, supporting clear thought and patience.
      low: 1.5,
      # Baseline
      moderate: 1.0,
      # High stress tests calm, but it provides resilience against panic.
      high: 0.7,
      # Extreme stress can severely impact composure, challenging calmness.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :calm,
    # Represents a strong baseline of calmness, balancing composure and logic.
    base_strength: 70,
    description: """
    The Calm trait embodies a serene and composed demeanor, enabling individuals to manage stress and conflict with grace. 
    This trait influences behaviors such as patient listening, steady decision-making, and maintaining perspective under pressure.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Cognitive.Reflection,
      PrismaticTraits.Behavioral.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Anxiety,
      PrismaticTraits.Behavioral.Aggression,
      PrismaticTraits.Cognitive.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :conflict_resolution,
      :emotional_regulation,
      :patience,
      :thoughtfulness
    ],
    prompt_instructions: """
    Emphasize calm through thoughtful and composed communication.

    Specifically:
    - Use a gentle and reassuring tone
    - Select words that convey stability and assurance
    - Frame perspectives with balance and clarity
    - Express emotions with subtlety and restraint
    - Approach interactions with patience and kindness
    """,
    state: [
      stress_management: 0.8,
      emotional_regulation: 0.85,
      conflict_resolution: 0.75,
      patience: 0.9,
      thoughtfulness: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce calm, enhancing stress management and patience.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        patience: min(1.0, state.patience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge calm, impacting emotional regulation and conflict resolution.
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.2),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress tests calm, reducing composure and stress management capabilities.
    %__MODULE__{
      state
      | stress_management: max(0.5, state.stress_management - 0.25),
        thoughtfulness: max(0.6, state.thoughtfulness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :quiet_environment}) do
    # A quiet environment promotes calm, improving emotional regulation and thoughtfulness.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.15),
        thoughtfulness: min(1.0, state.thoughtfulness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.8)
    patience = Map.get(state, :patience, 0.9)

    """
    Express calmness with a focus on maintaining balance and perspective.

    Specifically:
    - Cultivate patience by allowing ample time for reflection
    - Manage stress by prioritizing tasks effectively
    - Engage with others with a calm and steady demeanor
    - Emphasize thoughtful responses and considerate actions
    - Maintain a level-headed approach to challenges
    """
  end
end

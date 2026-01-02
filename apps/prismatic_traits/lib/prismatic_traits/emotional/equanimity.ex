defmodule PrismaticTraits.Emotional.Equanimity do
  @moduledoc """
  Equanimity trait implementation representing a calm and balanced emotional state, particularly in challenging situations.

  This trait reflects a tendency toward maintaining composure and stability and influences how individuals respond to stress, pressure, and unexpected changes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the ability to stay calm and collected, enhancing equanimity.
      positive: 1.2,
      # Baseline state, where no external factors significantly alter the trait.
      neutral: 1.0,
      # Negative interactions might challenge equanimity, but the trait helps in not overreacting.
      negative: 0.8,
      # During conflict, equanimity helps reduce emotional spikes, although it may be tested.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress supports the maintenance of equanimity, allowing for clear thinking.
      low: 1.1,
      # Moderate stress begins to test the limits of equanimity, requiring effort to maintain.
      moderate: 0.9,
      # High stress challenges equanimity, demanding significant resilience and control.
      high: 0.6
    },
    uncertainty: %{
      # Secure situations are neutral, with little effect on equanimity.
      secure: 1.0,
      # Uncertainty can test equanimity, as it requires managing emotions amidst ambiguity.
      uncertain: 0.85,
      # Chaotic environments greatly challenge equanimity, requiring strong internal balance.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :equanimity,
    # Reflects a reasonably strong baseline intensity for maintaining emotional balance
    base_strength: 70,
    description: """
    Equanimity represents an individual's capacity to remain calm and composed under pressure. 
    It influences behaviors such as thoughtful decision-making, effective stress management, and balanced communication styles. 
    Those with high equanimity are often seen as stable, reliable, and resilient.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Mindfulness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Social.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :decision_making,
      :conflict_resolution,
      :emotional_regulation,
      :interpersonal_communication
    ],
    prompt_instructions: """
    Express equanimity by maintaining a calm and steady demeanor in all situations.

    Specifically:
    - Use a composed and measured tone
    - Choose language that reflects balance and stability
    - Frame discussions from a neutral, unbiased perspective
    - Express emotions with subtlety and control
    - Approach interactions with patience and understanding
    """,
    state: [
      stress_management: 0.75,
      decision_making: 0.7,
      emotional_regulation: 0.8,
      conflict_resolution: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster equanimity, enhancing stress management and emotional regulation.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can challenge equanimity, slightly reducing the ability to manage stress and resolve conflicts effectively.
    %__MODULE__{
      state
      | stress_management: max(0.5, state.stress_management - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress situations test equanimity, decreasing decision making and emotional regulation temporarily.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.15),
        emotional_regulation: max(0.5, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    decision_making = Map.get(state, :decision_making, 0.65)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.75)

    """
    Express equanimity by focusing on maintaining a calm and composed interaction style.

    Specifically:
    - Manage stress effectively by prioritizing tasks and maintaining a balanced workload
    - Make decisions with clarity and without haste, ensuring thorough consideration of all options
    - Frame communication to be neutral and balanced, avoiding emotional extremes
    - Maintain a steady tone and controlled emotional expression, even during challenging situations
    """
  end
end

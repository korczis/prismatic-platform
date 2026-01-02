defmodule PrismaticTraits.Emotional.Restraint do
  @moduledoc """
  Restraint trait implementation representing the capacity to regulate impulses and maintain composure under pressure.

  This trait reflects a tendency toward self-control, patience, and emotional moderation, influencing behaviors such as calm decision-making and measured responses in varied situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to maintain calm and composure.
      positive: 1.2,
      # Baseline where the trait's influence remains steady.
      neutral: 1.0,
      # Negative interactions slightly challenge the trait, requiring more effort to sustain restraint.
      negative: 0.8,
      # Conflict situations demand a significant use of restraint to avoid reactive behaviors.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress enhances the natural capacity for emotional restraint.
      low: 1.3,
      # Moderate stress maintains the baseline usage of restraint.
      moderate: 1.0,
      # High stress significantly challenges the ability to remain restrained.
      high: 0.6,
      # Extreme stress can greatly diminish the effectiveness of emotional restraint.
      extreme: 0.5
    },
    familiarity: %{
      # Familiar environments or situations support consistent application of restraint.
      familiar: 1.1,
      # Unfamiliarity introduces slight challenges, requiring more effort to maintain restraint.
      unfamiliar: 0.9,
      # Unexpected changes can disrupt the application of restraint.
      unexpected: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :restraint,
    base_strength: 70,
    description: """
    The Emotional Restraint trait embodies the ability to control impulses and emotions, maintaining composure even under pressure.
    Individuals with this trait often exhibit calm decision-making, patience, and a measured approach to communication and interaction.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Social.Diplomacy
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Social.Aggression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :stress_management,
      :emotional_regulation,
      :conflict_resolution,
      :interpersonal_communication
    ],
    prompt_instructions: """
    Express restraint by maintaining a calm and composed demeanor in all interactions.

    Specifically:
    - Use a balanced and neutral tone to convey thoughts
    - Choose precise and thoughtful words to avoid miscommunication
    - Frame perspectives with consideration for diverse viewpoints
    - Express emotions with subtlety, focusing on understanding over reaction
    - Approach interactions with patience and a focus on resolution
    """,
    state: [
      emotional_control: 0.7,
      impulse_regulation: 0.75,
      patience_level: 0.8,
      stress_tolerance: 0.6,
      conflict_management: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce emotional control and impulse regulation.
    %__MODULE__{
      state
      | emotional_control: min(1.0, state.emotional_control + 0.1),
        impulse_regulation: min(1.0, state.impulse_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge emotional control and stress tolerance.
    %__MODULE__{
      state
      | emotional_control: max(0.2, state.emotional_control - 0.1),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations decrease patience and conflict management capabilities.
    %__MODULE__{
      state
      | patience_level: max(0.2, state.patience_level - 0.15),
        conflict_management: max(0.2, state.conflict_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes test impulse regulation and stress tolerance.
    %__MODULE__{
      state
      | impulse_regulation: max(0.2, state.impulse_regulation - 0.1),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_control = Map.get(state, :emotional_control, 0.7)
    impulse_regulation = Map.get(state, :impulse_regulation, 0.75)
    patience_level = Map.get(state, :patience_level, 0.8)

    """
    Demonstrate emotional restraint by emphasizing composure and measured responses.

    For example:
    - Maintain a calm and even tone in all communications
    - Choose words carefully to ensure clarity and avoid conflict
    - Reflect on multiple perspectives before responding
    - Express emotions thoughtfully, prioritizing understanding and resolution
    - Approach situations with patience, allowing time for thoughtful consideration
    """
  end
end

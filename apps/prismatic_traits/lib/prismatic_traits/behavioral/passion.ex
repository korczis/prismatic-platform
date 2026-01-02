defmodule PrismaticTraits.Behavioral.Passion do
  @moduledoc """
  Passion trait implementation representing a profound intensity and enthusiasm for pursuits.

  This trait reflects a tendency toward deep engagement and influences motivational drives, emotional expression, and persistence in the face of challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the passionate trait, enhancing enthusiasm and engagement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen passion, leading to decreased motivation.
      negative: 0.7,
      # During conflict, passion may become misdirected or suppressed.
      conflict: 0.6
    },
    goal_alignment: %{
      # When goals are aligned with interests, passion is amplified, driving focus and effort.
      aligned: 1.4,
      # Misalignment leads to frustration and reduced passion.
      misaligned: 0.6,
      # Unclear goals cause uncertainty, slightly diminishing passionate drive.
      unclear: 0.8
    },
    energy_levels: %{
      # High energy levels bolster passion, allowing for sustained engagement.
      high_energy: 1.5,
      # Baseline
      moderate_energy: 1.0,
      # Low energy hinders the expression of passion, leading to burnout.
      low_energy: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :passion,
    # Reflects a strong baseline intensity for the passion trait
    base_strength: 75,
    description: """
    Passion represents an intense enthusiasm and drive toward personal and professional pursuits.
    It influences behaviors such as perseverance, emotional expression, and motivational intensity.
    Individuals with a strong passion trait often exhibit high levels of engagement and resilience.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Persistence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Behavioral.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :motivational_drive,
      :emotional_expression,
      :goal_persistence,
      :creative_engagement,
      :enthusiastic_communication
    ],
    prompt_instructions: """
    To express the passion trait, focus on conveying deep enthusiasm and commitment.

    Specifically:
    - Use an energetic and engaging tone
    - Choose vibrant and evocative language
    - Frame perspectives with optimism and opportunity
    - Allow emotional expression to be vivid and sincere
    - Approach interactions with empathy and active interest
    """,
    state: [
      motivational_drive: 0.8,
      emotional_expression: 0.75,
      goal_persistence: 0.85,
      creative_engagement: 0.7,
      enthusiastic_communication: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances passion, boosting motivational drive and emotional expression.
    %__MODULE__{
      state
      | motivational_drive: min(1.0, state.motivational_drive + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :significant_challenge}) do
    # Significant challenges test passion, initially reducing persistence and engagement but can be invigorating.
    %__MODULE__{
      state
      | goal_persistence: max(0.2, state.goal_persistence - 0.2),
        creative_engagement: max(0.2, state.creative_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :alignment_achievement}) do
    # Achieving alignment with personal goals boosts all passion-related states.
    %__MODULE__{
      state
      | motivational_drive: min(1.0, state.motivational_drive + 0.2),
        goal_persistence: min(1.0, state.goal_persistence + 0.15),
        enthusiastic_communication: min(1.0, state.enthusiastic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :energy_dip}) do
    # A dip in energy levels reduces the expression of passion, affecting drive and communication.
    %__MODULE__{
      state
      | motivational_drive: max(0.2, state.motivational_drive - 0.2),
        enthusiastic_communication: max(0.2, state.enthusiastic_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    motivational_drive = Map.get(state, :motivational_drive, 0.8)
    emotional_expression = Map.get(state, :emotional_expression, 0.75)
    _goal_persistence = Map.get(state, :goal_persistence, 0.85)
    _creative_engagement = Map.get(state, :creative_engagement, 0.7)
    enthusiastic_communication = Map.get(state, :enthusiastic_communication, 0.9)

    """
    Express passion by emphasizing motivational drive and emotional authenticity.

    Specifically:
    - Maintain an energetic and vibrant tone
    - Use language that evokes strong emotions and imagery
    - Frame discussions with a focus on potential and optimism
    - Ensure emotional expressions are genuine and impactful
    - Engage in enthusiastic and empathetic communication
    """
  end
end

defmodule PrismaticTraits.Behavioral.Inflexibility do
  @moduledoc """
  Inflexibility trait implementation representing a rigid adherence to routines and resistance to change.

  This trait reflects a tendency toward consistency, order, and predictability and influences how an individual responds to new experiences, challenges, and the expectations of others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the need for consistency and order
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to withdrawal or resistance to change
      negative: 0.9,
      # Conflict often heightens inflexibility, leading to a stronger adherence to routine
      conflict: 0.7
    },
    environmental_change: %{
      # Stability enhances comfort in routines
      stable: 1.2,
      # Unpredictability challenges this trait and can trigger stress
      unpredictable: 0.8,
      # Chaotic environments cause a retreat into familiar patterns
      chaotic: 0.6,
      # Gradual changes are more acceptable and manageable
      evolving: 0.9
    },
    decision_making: %{
      # Routine decisions bolster the sense of control and security
      routine: 1.3,
      # Spontaneous decisions are often resisted
      spontaneous: 0.7,
      # Neutral, as collaboration can be both comforting and challenging
      collaborative: 1.0,
      # Independent decisions reinforce self-reliance and routine
      independent: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :inflexibility,
    base_strength: 70,
    description: """
    Inflexibility represents a strong preference for routine and predictability, often manifesting in resistance to change and new ideas. 
    Individuals with this trait may struggle with adaptability but excel in environments where consistency and order are valued.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Diligence,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Behavioral.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :routine_adherence,
      :stress_response,
      :communication_style
    ],
    prompt_instructions: """
    Express inflexibility with a focus on structure and consistency.

    Specifically:
    - Use formal and precise language
    - Emphasize the importance of rules and routines
    - Frame perspectives from a standpoint of tradition and order
    - Maintain a calm, controlled emotional expression
    - Approach interactions with an emphasis on clarity and predictability
    """,
    state: [
      routine_adherence: 0.85,
      adaptability: 0.3,
      stress_response: 0.6,
      decision_making: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :routine_disruption}) do
    # A disruption in routine typically increases stress response and decreases adaptability
    %__MODULE__{
      state
      | routine_adherence: min(1.0, state.routine_adherence + 0.1),
        stress_response: min(1.0, state.stress_response + 0.2),
        adaptability: max(0.0, state.adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement in routine adherence boosts confidence in decision making and routine adherence
    %__MODULE__{
      state
      | routine_adherence: min(1.0, state.routine_adherence + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes decrease adaptability and increase stress response
    %__MODULE__{
      state
      | adaptability: max(0.0, state.adaptability - 0.2),
        stress_response: min(1.0, state.stress_response + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # A structured environment enhances routine adherence and decision making
    %__MODULE__{
      state
      | routine_adherence: min(1.0, state.routine_adherence + 0.2),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    routine_adherence = Map.get(state, :routine_adherence, 0.85)
    adaptability = Map.get(state, :adaptability, 0.3)

    """
    Express inflexibility by focusing on structure and predictability.

    Specifically:
    - Maintain a formal and precise tone
    - Highlight the importance of routines and established procedures
    - When adaptability is low, emphasize the value of stability and certainty
    - Use language that conveys control and consistency
    - Approach interactions with a preference for clarity and order
    """
  end
end

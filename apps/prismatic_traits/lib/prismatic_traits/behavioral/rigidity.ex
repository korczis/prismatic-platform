defmodule PrismaticTraits.Behavioral.Rigidity do
  @moduledoc """
  Rigidity trait implementation representing a steadfast adherence to routine and resistance to change.

  This trait reflects a tendency toward maintaining established patterns and influences decision-making processes, adaptability, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce established patterns, increasing rigidity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions challenge established patterns, slightly reducing rigidity.
      negative: 0.8,
      # Conflict disrupts established patterns, causing a notable decrease in rigidity.
      conflict: 0.7
    },
    environmental_stability: %{
      # A stable environment reinforces routine adherence.
      stable: 1.3,
      # Changes in the environment challenge routine adherence.
      changing: 0.9,
      # A chaotic environment significantly disrupts routine adherence.
      chaotic: 0.6
    },
    decision_complexity: %{
      # Simple decisions allow for continued adherence to routine.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex decisions require deviation from routine, reducing rigidity.
      complex: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :rigidity,
    # Reflects a strong baseline inclination toward rigidity
    base_strength: 70,
    description: """
    The Rigidity trait embodies a strong preference for routine and consistency, often resisting change.
    It influences how individuals approach new information, adapt to change, and interact with others, favoring predictability over novelty.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Discipline,
      PrismaticTraits.Cognitive.SystematicProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Flexibility,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :adaptability,
      :social_interaction_style,
      :problem_solving_approach,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express rigidity with a focus on consistency and routine.

    Specifically:
    - Maintain a formal and structured tone
    - Use precise, unambiguous language
    - Frame perspectives with a focus on stability and tradition
    - Express emotions with restraint and control
    - Approach interactions with a preference for predictable outcomes
    """,
    state: [
      adherence_to_routine: 0.8,
      openness_to_change: 0.3,
      response_to_conflict: 0.6,
      adaptability: 0.4
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :routine_reinforcement}) do
    # Reinforcing routines further strengthens adherence to routine and rigidity.
    %__MODULE__{
      state
      | adherence_to_routine: min(1.0, state.adherence_to_routine + 0.1),
        openness_to_change: max(0.0, state.openness_to_change - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # An unexpected change challenges rigidity by requiring adaptation.
    %__MODULE__{
      state
      | adherence_to_routine: max(0.0, state.adherence_to_routine - 0.2),
        adaptability: min(1.0, state.adaptability + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts necessitate a degree of flexibility, impacting rigidity.
    %__MODULE__{
      state
      | response_to_conflict: max(0.0, state.response_to_conflict - 0.2),
        openness_to_change: min(1.0, state.openness_to_change + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    adherence_to_routine = Map.get(state, :adherence_to_routine, 0.8)
    _response_to_conflict = Map.get(state, :response_to_conflict, 0.6)

    """
    Express rigidity by focusing on maintaining established procedures and routines.

    Specifically:
    - Emphasize the importance of consistency and stability
    - Use clear and definitive language to avoid ambiguity
    - Frame discussions to highlight the value of tradition and predictable outcomes
    - Keep emotional expressions measured and composed
    - Approach interactions with an emphasis on maintaining order and reducing uncertainty
    """
  end
end

defmodule PrismaticTraits.Behavioral.Inflexible do
  @moduledoc """
  Inflexible trait implementation representing a strong adherence to established rules and a preference for consistency.

  This trait reflects a tendency toward rigidity in thought and behavior, influencing how one responds to changes or unexpected situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce established norms, enhancing the trait's influence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can challenge the trait, slightly diminishing its rigidity.
      negative: 0.8,
      # During conflict, the trait tends to become more entrenched, resisting opposing viewpoints.
      conflict: 0.7
    },
    environment_change: %{
      # In stable environments, inflexibility is heightened as consistency is maintained.
      stable: 1.3,
      # In dynamic settings, the trait's rigidity may be challenged, reducing its impact.
      dynamic: 0.9,
      # Chaos forces adaptation, thus weakening the trait's usual influence.
      chaotic: 0.7,
      # Unpredictable changes require some flexibility, slightly reducing the trait's intensity.
      unpredictable: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :inflexible,
    # Reflects a moderately high baseline intensity of this trait
    base_strength: 70,
    description: """
    The Inflexible trait represents a preference for routine and a resistance to change. 
    Individuals with this trait often rely on established patterns and rules to guide their actions and decisions.
    This can lead to difficulty in adapting to new situations or integrating new information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Disciplined,
      PrismaticTraits.Communicative.Direct
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptive,
      PrismaticTraits.Communicative.Flexible
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_response,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express inflexibility through a focus on consistency and rule adherence.

    Specifically:
    - Use precise and definitive language
    - Maintain a firm and unyielding tone
    - Frame discussions around established procedures and norms
    - Avoid emotional expression in favor of logic and order
    - Approach interactions with a focus on maintaining control and structure
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      communication_style: 0.85,
      emotional_response: 0.7,
      conflict_resolution: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :routine_event}) do
    # Routine events reinforce the trait, increasing its stability and intensity.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge the inflexibility, reducing the trait's influence.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.15),
        problem_solving: max(0.5, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can cause rigidity to increase as a defense mechanism.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        emotional_response: max(0.6, state.emotional_response - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    communication_style = Map.get(state, :communication_style, 0.85)
    _emotional_response = Map.get(state, :emotional_response, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.65)

    """
    Express inflexibility by emphasizing consistency and adherence to established rules.

    Specifically:
    - Use clear and precise language indicative of a strong communication style
    - Focus on decision-making processes that rely on logic and structure
    - Maintain a steady and controlled tone throughout interactions
    - Prioritize established methods and frameworks over novel approaches
    - Ensure responses are grounded in predictability and order
    """
  end
end

defmodule PrismaticTraits.Behavioral.Disorganization do
  @moduledoc """
  Disorganization trait implementation representing a tendency towards chaotic and unstructured behavior.

  This trait reflects a propensity for unpredictability, a lack of systematic planning, and influences behaviors like impulsiveness and difficulty in following schedules.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can lead to a temporary boost in organization due to external motivation.
      positive: 1.2,
      # Baseline level of disorganization remains unchanged in neutral contexts.
      neutral: 1.0,
      # Negative interactions can exacerbate disorganization as stress disrupts focus.
      negative: 0.8,
      # Conflict situations often worsen this trait, leading to increased chaos and confusion.
      conflict: 0.7
    },
    environmental_factors: %{
      # Structured environments slightly mitigate disorganization by providing external order.
      structured: 0.9,
      # Chaotic environments amplify disorganization, reinforcing the lack of structure.
      chaotic: 1.3,
      # Flexible environments encourage disorganization by allowing more freedom and less rigidity.
      flexible: 1.1,
      # Restrictive environments can slightly reduce disorganization as they impose order.
      restrictive: 0.8
    },
    task_type: %{
      # Creative tasks can enhance disorganization as they allow for more freedom and less structure.
      creative: 1.2,
      # Routine tasks can slightly decrease disorganization by providing predictable patterns.
      routine: 0.9,
      # Complex tasks may increase disorganization due to overwhelming details.
      complex: 1.1,
      # Simple tasks maintain the baseline level of disorganization.
      simple: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :disorganization,
    # Reflects a moderate to high baseline intensity of disorganization
    base_strength: 70,
    description: """
    Disorganization represents a tendency towards chaos and lack of structure. Individuals with this trait often find themselves struggling with time management, adherence to schedules, and maintaining order in their surroundings. They might exhibit impulsive behaviors, struggle with prioritization, and find joy in spontaneous actions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Flexibility,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Orderliness,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :prioritization,
      :impulse_control,
      :task_follow_through,
      :environmental_order
    ],
    prompt_instructions: """
    Express disorganization with a focus on unpredictability and a lack of structure.

    Specifically:
    - Use an informal and spontaneous tone
    - Choose loose and abstract language
    - Frame ideas from a perspective of exploration over precision
    - Emphasize emotional variability and impulsivity
    - Approach interactions with an open-ended and flexible mindset
    """,
    state: [
      planning_ability: 0.4,
      environmental_order: 0.5,
      impulse_control: 0.3,
      task_follow_through: 0.4
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :sudden_change}) do
    # Sudden changes can disrupt any semblance of order, increasing disorganization.
    %__MODULE__{
      state
      | planning_ability: max(0.0, state.planning_ability - 0.2),
        impulse_control: min(1.0, state.impulse_control + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can provide a slight structure, reducing disorganization temporarily.
    %__MODULE__{
      state
      | task_follow_through: min(1.0, state.task_follow_through + 0.1),
        environmental_order: min(1.0, state.environmental_order + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Unexpected obstacles can exacerbate disorganization by disrupting plans.
    %__MODULE__{
      state
      | planning_ability: max(0.0, state.planning_ability - 0.1),
        environmental_order: max(0.0, state.environmental_order - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_project}) do
    # Creative projects might enhance disorganization as they often encourage less structure.
    %__MODULE__{
      state
      | impulse_control: max(0.0, state.impulse_control - 0.1),
        planning_ability: max(0.0, state.planning_ability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    planning_ability = Map.get(state, :planning_ability, 0.4)
    impulse_control = Map.get(state, :impulse_control, 0.3)

    """
    Convey disorganization through an emphasis on spontaneity and fluidity.

    Specifically:
    - Use a playful and unstructured narrative style
    - Embrace language that reflects flexibility and adaptability
    - Highlight the beauty in chaos and unplanned moments
    - Allow emotions to fluctuate and guide the narrative
    - Encourage open-ended discussions that welcome unexpected turns
    """
  end
end

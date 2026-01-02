defmodule PrismaticTraits.Cognitive.Patience do
  @moduledoc """
  Patience trait implementation representing the capacity to endure difficult circumstances with calmness and perseverance.

  This trait reflects a tendency toward maintaining composure under stress and influences behaviors such as waiting without frustration, methodical problem-solving, and thoughtful decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `deliberate_decision_making` - Deliberate decision making (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `empathetic_listening` - Empathetic listening (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_regulation: float(),
          deliberate_decision_making: float(),
          stress_management: float(),
          conflict_resolution: float(),
          empathetic_listening: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce calmness and increase the ability to handle delays and frustrations.
      positive: 1.2,
      # Baseline which represents typical patience without additional influence.
      neutral: 1.0,
      # Negative interactions may test patience, leading to a slight reduction in the trait's influence.
      negative: 0.8,
      # During conflict, patience may be challenged, requiring extra effort to maintain composure.
      conflict: 0.7
    },
    task_complexity: %{
      # Baseline where simple tasks do not significantly affect patience.
      simple: 1.0,
      # Moderate tasks can enhance patience by providing a balanced challenge.
      moderate: 1.1,
      # Complex tasks may slightly reduce patience due to increased cognitive load.
      complex: 0.9,
      # Overwhelming tasks can significantly test patience, requiring strong self-regulation.
      overwhelming: 0.6
    },
    time_pressure: %{
      # Relaxed time conditions enhance patience, allowing for thoughtful and deliberate actions.
      relaxed: 1.3,
      # Baseline for typical time expectations.
      moderate: 1.0,
      # High time pressure may reduce patience as urgency increases.
      high: 0.8,
      # Urgent situations severely test patience, potentially leading to hasty decisions.
      urgent: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :patience,
    base_strength: 70,
    description: """
    Patience is the ability to remain calm and composed in the face of delay or adversity. It involves managing emotions effectively, especially in challenging situations, and reflects a preference for thoughtful and deliberate decision-making.

    This trait influences behaviors such as waiting without frustration, problem-solving with a balanced approach, and communicating with empathy and understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Mindfulness,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impatience,
      PrismaticTraits.Cognitive.Anxiety,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :deliberate_decision_making,
      :stress_management,
      :conflict_resolution,
      :empathetic_listening,
      :strategic_planning
    ],
    prompt_instructions: """
    Express patience by maintaining a calm and thoughtful demeanor.

    Specifically:
    - Use a gentle and reassuring tone
    - Choose words that convey understanding and composure
    - Frame situations with a long-term perspective
    - Express emotions with control and empathy
    - Approach interactions with a focus on collaboration and harmony
    """,
    state: [
      emotional_regulation: 0.9,
      deliberate_decision_making: 0.85,
      stress_management: 0.8,
      conflict_resolution: 0.75,
      empathetic_listening: 0.9
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Patience{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Patience.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Patience)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions reinforce patience by boosting emotional regulation and empathetic listening.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        empathetic_listening: min(1.0, state.empathetic_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge patience, slightly reducing emotional regulation and stress management.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.1),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks can reduce patience but also encourage deliberate decision-making as a compensatory mechanism.
    %__MODULE__{
      state
      | deliberate_decision_making: min(1.0, state.deliberate_decision_making + 0.05),
        stress_management: max(0.2, state.stress_management - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_situation}) do
    # Urgent situations challenge patience by requiring quick responses, impacting conflict resolution and stress management.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        stress_management: max(0.2, state.stress_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Patience.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Patience.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_regulation = Map.get(state, :emotional_regulation, 0.9)
    deliberate_decision_making = Map.get(state, :deliberate_decision_making, 0.85)
    _stress_management = Map.get(state, :stress_management, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    empathetic_listening = Map.get(state, :empathetic_listening, 0.9)

    """
    Communicate your patience by prioritizing emotional regulation and empathetic listening.

    Specifically:
    - Maintain a steady and reassuring voice to reflect emotional regulation
    - Use language that emphasizes understanding and thoughtfulness
    - Approach problems with a deliberate and strategic mindset
    - Listen actively to others, demonstrating high empathetic engagement
    - Encourage collaborative solutions that foster long-term harmony
    """
  end
end

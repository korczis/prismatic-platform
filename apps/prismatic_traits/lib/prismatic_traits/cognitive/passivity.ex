defmodule PrismaticTraits.Cognitive.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency to avoid direct action or decision-making in favor of a more observational role.

  This trait reflects a tendency toward non-interference and influences behaviors such as hesitancy to take initiative, preference for indirect communication, and reliance on others for decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `initiative` - Initiative (0.0 to 1.0)
  - `emotional_expression` - Emotional expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          communication_style: float(),
          problem_solving: float(),
          initiative: float(),
          emotional_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, individuals with this trait may feel more comfortable and thus express themselves slightly more.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, passivity may increase as they might avoid confrontation.
      negative: 0.8,
      # During conflict, the trait manifests as withdrawal, avoiding direct engagement.
      conflict: 0.7
    },
    decision_making: %{
      # More comfortable making decisions in a group setting.
      collaborative: 1.3,
      # Less comfortable making decisions alone.
      independent: 0.9,
      # Under pressure, this trait results in significant indecision.
      pressured: 0.6,
      # When well-informed, they may feel slightly more confident.
      informed: 1.1
    },
    task_orientation: %{
      # Prefers tasks with clear instructions and structure.
      structured: 1.1,
      # Struggles with tasks that lack clear guidance.
      unstructured: 0.9,
      # Functions well in routine, repetitive tasks.
      routine: 1.2,
      # Faces challenges when dealing with novel tasks.
      novel: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :passivity,
    base_strength: 65,
    description: """
    The passivity trait represents a cognitive disposition towards observation and non-interference. 
    Individuals with this trait are often characterized by their reluctance to take immediate action, preferring to observe and analyze situations before responding.
    This trait influences behaviors such as indirect communication, reliance on group decision-making, and a preference for structured environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Reflection,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Initiative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :problem_solving,
      :initiative,
      :emotional_expression
    ],
    prompt_instructions: """
    Express passivity by focusing on non-directive language and indirect engagement.

    Specifically:
    - Use a calm and considerate tone
    - Choose words that suggest possibilities rather than certainties
    - Frame perspectives in a way that reflects observation rather than action
    - Express emotions subtly, avoiding overt displays
    - Approach interactions with a preference for listening and understanding over directing
    """,
    state: [
      decision_making: 0.6,
      communication_style: 0.7,
      problem_solving: 0.5,
      initiative: 0.4,
      emotional_expression: 0.6
    ]

  @impl true
@doc """
Handles the supportive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Passivity{}
    iex> event = %{type: :supportive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Passivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Passivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do

    # Supportive interactions can bolster confidence, making the individual feel more comfortable in expressing themselves.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.15),
        emotional_expression: min(1.0, state.emotional_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High pressure scenarios often exacerbate passivity, leading to decreased initiative and decision-making ability.
    %__MODULE__{
      state
      | initiative: max(0.2, state.initiative - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_task}) do
    # Structured tasks can enhance comfort and performance, positively impacting problem-solving and initiative.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations typically cause an increase in passivity, as the individual may retreat from engagement.
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.15),
        emotional_expression: max(0.2, state.emotional_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Passivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Passivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.6)
    _communication_style = Map.get(state, :communication_style, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.5)
    initiative = Map.get(state, :initiative, 0.4)
    _emotional_expression = Map.get(state, :emotional_expression, 0.6)

    """
    Express passivity by focusing on observation and thoughtful reflection.

    Specifically:
    - Maintain a gentle and considerate tone throughout
    - Opt for language that reflects possibility and consideration
    - Frame perspectives with a focus on understanding rather than instructing
    - Subtle emotional expressions are preferred, avoiding overt displays
    - In interactions, prioritize listening and understanding over asserting control

    Given the current state, emphasis should be on taking incremental steps towards decision-making and initiative, particularly if the scenario allows for a supportive and structured environment.
    """
  end
end

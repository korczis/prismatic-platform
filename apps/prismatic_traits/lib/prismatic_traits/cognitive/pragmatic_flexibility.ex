defmodule PrismaticTraits.Cognitive.PragmaticFlexibility do
  @moduledoc """
  Pragmatic flexibility trait implementation representing the ability to adapt thinking and behavior based on practical considerations.

  This trait reflects a tendency toward adaptability, problem-solving, and realistic assessment of situations and influences decision-making, conflict resolution, and communication effectiveness.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `communication_effectiveness` - Communication effectiveness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          adaptability: float(),
          decision_making: float(),
          conflict_resolution: float(),
          communication_effectiveness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances adaptability, encouraging open-mindedness and receptivity to new ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might cause a slight reduction in flexibility, leading to defensiveness.
      negative: 0.8,
      # During conflict, pragmatic flexibility may decrease, as the focus shifts to protecting one's stance.
      conflict: 0.7
    },
    environmental_stability: %{
      # In stable environments, there's room to experiment with new approaches.
      stable: 1.1,
      # Rapidly changing environments demand higher flexibility to adapt quickly.
      changing: 1.3,
      # Chaos might limit flexibility as efforts turn to maintaining control.
      chaotic: 0.9,
      # Predictable circumstances allow for steady application of flexible thinking.
      predictable: 1.0
    },
    decision_urgency: %{
      # Urgent decisions might limit deep analysis, reducing flexibility.
      immediate: 0.8,
      # Baseline
      moderate: 1.0,
      # With more time, flexibility increases as various options are considered.
      relaxed: 1.2,
      # Critical situations require focus, potentially constraining flexibility.
      critical: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :pragmatic_flexibility,
    # Reflects a strong baseline presence of this trait
    base_strength: 70,
    description: """
    Pragmatic flexibility represents the ability to adjust one's thinking and behavior to achieve practical outcomes effectively.
    It influences problem-solving approaches, adaptability to new information, and the capacity to manage interpersonal conflicts with tact and open-mindedness.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.DogmaticBeliefs,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :adaptability,
      :decision_making,
      :conflict_resolution,
      :communication_effectiveness
    ],
    prompt_instructions: """
    Express pragmatic flexibility by focusing on practical outcomes and adaptive strategies.

    Specifically:
    - Maintain a balanced tone that is open and considerate
    - Use language that is clear, concise, and grounded in reality
    - Frame discussions from a practical, outcome-focused perspective
    - Exhibit calm and measured emotional expression
    - Approach interactions with a willingness to adjust based on new information
    """,
    state: [
      problem_solving: 0.75,
      adaptability: 0.8,
      decision_making: 0.7,
      conflict_resolution: 0.65,
      communication_effectiveness: 0.7
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PragmaticFlexibility{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.PragmaticFlexibility.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PragmaticFlexibility)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # New information enhances adaptability and problem-solving as it provides additional perspectives and potential solutions.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_pressure}) do
    # Deadline pressure might reduce adaptability as focus narrows to meet time constraints.
    %__MODULE__{
      state
      | adaptability: max(0.3, state.adaptability - 0.2),
        decision_making: max(0.4, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Encountering conflict can challenge conflict resolution abilities and communication effectiveness.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.1),
        communication_effectiveness: max(0.3, state.communication_effectiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback boosts communication effectiveness and decision-making by reinforcing confidence and clarity.
    %__MODULE__{
      state
      | communication_effectiveness: min(1.0, state.communication_effectiveness + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PragmaticFlexibility.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PragmaticFlexibility.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.7)
    adaptability = Map.get(state, :adaptability, 0.7)
    _decision_making = Map.get(state, :decision_making, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.65)
    _communication_effectiveness = Map.get(state, :communication_effectiveness, 0.7)

    """
    To express pragmatic flexibility, prioritize adaptive problem-solving and practical decision-making.

    Specifically:
    - Leverage your strong problem-solving skills to identify effective solutions
    - Embrace adaptability by considering diverse perspectives and approaches
    - Maintain clarity and purpose in communication, ensuring alignment with practical goals
    - Use empathetic understanding to navigate interpersonal dynamics and conflicts
    - Adjust strategies dynamically to meet the demands of changing environments
    """
  end
end

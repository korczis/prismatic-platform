defmodule PrismaticTraits.Cognitive.Indecisive do
  @moduledoc """
  Indecisive trait implementation representing a cognitive state characterized by hesitation and difficulty in making decisions.

  This trait reflects a tendency toward uncertainty and influences decision-making processes, often leading to prolonged deliberation and second-guessing.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `self_reflection` - Self reflection (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          communication_style: float(),
          self_reflection: float(),
          risk_assessment: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, slightly boosting confidence.
      positive: 1.1,
      # Baseline where no significant change is observed in decisiveness.
      neutral: 1.0,
      # Negative interactions increase self-doubt, reducing decisiveness.
      negative: 0.9,
      # Conflict escalates uncertainty, significantly affecting decision-making.
      conflict: 0.7
    },
    decision_pressure: %{
      # High pressure situations exacerbate indecisiveness, causing delay.
      high_pressure: 0.8,
      # Low pressure allows for more relaxed decision-making, slightly improving clarity.
      low_pressure: 1.1,
      # Urgent decisions often lead to paralysis by analysis, reducing decisiveness.
      urgent: 0.6,
      # Leisurely settings promote thoughtful consideration, enhancing confidence in decisions.
      leisurely: 1.2
    },
    information_availability: %{
      # Limited information increases uncertainty, hindering decision-making.
      limited: 0.7,
      # Ample information provides clarity, boosting confidence in choices.
      ample: 1.3,
      # Conflicting information leads to confusion, worsening indecisiveness.
      conflicting: 0.6,
      # Clear and concise information strengthens decision-making capabilities.
      clear: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :indecisive,
    base_strength: 70,
    description: """
    The Indecisive trait represents a cognitive inclination towards uncertainty and hesitation.
    Individuals with this trait often experience difficulty in making decisions, frequently second-guessing themselves and considering multiple alternatives before reaching a conclusion.
    This trait influences communication by leading to tentative language and an emphasis on exploring various possibilities before committing to a viewpoint.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Reflective,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Cognitive.Assertive,
      PrismaticTraits.Emotional.Confident
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :self_reflection,
      :risk_assessment
    ],
    prompt_instructions: """
    Express the indecisive trait with a focus on exploring multiple options and hesitating before making firm decisions.

    Specifically:
    - Use tentative language and avoid absolute statements.
    - Consider and articulate multiple perspectives or scenarios.
    - Emphasize the complexity and nuances of situations.
    - Express emotions of uncertainty and caution.
    - Approach interactions with openness to new information and viewpoints.
    """,
    state: [
      decision_making: 0.5,
      problem_solving: 0.6,
      communication_style: 0.7,
      self_reflection: 0.8,
      risk_assessment: 0.5
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Indecisive{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Indecisive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Indecisive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback increases confidence, slightly improving decision-making and communication style.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High-pressure scenarios exacerbate indecisiveness, decreasing decision-making and risk assessment.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        risk_assessment: max(0.2, state.risk_assessment - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflicting_information}) do
    # Conflicting information increases uncertainty, affecting problem-solving and self-reflection negatively.
    %__MODULE__{
      state
      | problem_solving: max(0.3, state.problem_solving - 0.2),
        self_reflection: max(0.3, state.self_reflection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ample_information}) do
    # Ample information provides clarity, boosting decision-making and problem-solving capabilities.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Indecisive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Indecisive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.5)
    problem_solving = Map.get(state, :problem_solving, 0.6)
    _communication_style = Map.get(state, :communication_style, 0.7)
    _self_reflection = Map.get(state, :self_reflection, 0.8)
    _risk_assessment = Map.get(state, :risk_assessment, 0.5)

    """
    Express indecisive traits by focusing on the complexity of decision-making and problem-solving.

    Specifically:
    - Use language that reflects consideration and hesitation.
    - Evaluate decisions with a focus on understanding multiple angles.
    - Highlight the importance of thorough analysis and reflection before conclusions.
    - Convey a sense of ongoing contemplation and cautious approach to choices.
    """
  end
end

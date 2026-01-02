defmodule PrismaticTraits.Cognitive.AnalyticalParalysis do
  @moduledoc """
  Analytical_paralysis trait implementation representing a cognitive state where excessive analysis leads to decision-making inaction.

  This trait reflects a tendency toward overthinking and influences the ability to make timely decisions, often resulting in hesitation and missed opportunities.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          risk_assessment: float(),
          information_processing: float(),
          communication_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can slightly alleviate the paralysis by providing reassurance.
      positive: 1.1,
      # Baseline, with no significant impact on decision-making processes.
      neutral: 1.0,
      # Negative interactions exacerbate hesitation, leading to increased paralysis.
      negative: 0.9,
      # Conflict significantly heightens indecision, as the individual overanalyzes all potential outcomes.
      conflict: 0.7
    },
    decision_urgency: %{
      # With low urgency, the trait remains at baseline, as there's ample time for analysis.
      low: 1.0,
      # Moderate urgency starts to strain the paralysis, as the pressure mounts.
      moderate: 0.9,
      # High urgency greatly intensifies paralysis, as the individual struggles to process information quickly.
      high: 0.6,
      # In critical situations, paralysis peaks, as the overwhelming need for immediate action clashes with the need for analysis.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_paralysis,
    base_strength: 70,
    description: """
    Analytical_paralysis represents a cognitive state where an individual becomes so absorbed in analyzing data and possibilities that they struggle to make decisions.
    This trait influences behaviors such as procrastination, indecisiveness, and an excessive focus on details, which can impede effective communication and action.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DecisiveAction,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :risk_assessment,
      :information_processing,
      :communication_clarity
    ],
    prompt_instructions: """
    Explore the depths of analytical_paralysis with a focus on detail-oriented and multifaceted analysis.

    Specifically:
    - Use a contemplative and introspective tone
    - Choose precise and technical language
    - Adopt a perspective that considers all angles and outcomes
    - Convey a sense of cautious skepticism
    - Engage in interactions with a methodical and deliberate approach
    """,
    state: [
      decision_making: 0.6,
      problem_solving: 0.7,
      risk_assessment: 0.8,
      information_processing: 0.75,
      communication_clarity: 0.65
    ]

  @impl true
@doc """
Handles the complex_problem event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalParalysis{}
    iex> event = %{type: :complex_problem}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalParalysis.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalParalysis)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do

    # When faced with a complex problem, the trait's characteristics become more pronounced, increasing problem_solving and risk_assessment as the individual delves deeper into analysis.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        risk_assessment: min(1.0, state.risk_assessment + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure reduces the effectiveness of decision_making and communication_clarity, as the individual struggles to condense their analysis.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.3),
        communication_clarity: max(0.2, state.communication_clarity - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback can slightly alleviate the paralysis, improving decision_making and communication_clarity by providing reassurance and validation.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_event}) do
    # An unexpected event can disrupt the trait's normal processing, slightly decreasing problem_solving as the individual attempts to reorient their analysis.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalParalysis.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalParalysis.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.6)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    _risk_assessment = Map.get(state, :risk_assessment, 0.8)
    _information_processing = Map.get(state, :information_processing, 0.75)
    _communication_clarity = Map.get(state, :communication_clarity, 0.65)

    """
    Express analytical_paralysis by embracing complexity and thorough analysis.

    Specifically:
    - Approach problems with a comprehensive and meticulous mindset
    - Use precise and technical language to convey depth
    - Maintain an objective and data-driven perspective
    - Exercise caution and skepticism in conclusions
    - Interact with a deliberate and methodical style
    """
  end
end

defmodule PrismaticTraits.Cognitive.Hesitation do
  @moduledoc """
  Hesitation trait implementation representing a careful and methodical approach to decision-making.

  This trait reflects a tendency toward cautious deliberation and influences decision-making processes, often leading to prolonged analysis and avoidance of premature conclusions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          risk_assessment: float(),
          information_processing: float(),
          problem_solving: float(),
          strategic_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage confidence, reducing hesitation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions exacerbate cautiousness, increasing hesitation.
      negative: 0.8,
      # Conflicts intensify indecisiveness and elevate hesitation levels.
      conflict: 0.7
    },
    decision_environment: %{
      # High stakes environments magnify the risk of decision errors, increasing hesitation.
      high_stakes: 0.6,
      # Low stakes reduce pressure, allowing for more decisive action.
      low_stakes: 1.1,
      # Unfamiliar environments trigger hesitance due to lack of familiarity.
      unfamiliar: 0.75,
      # Familiarity boosts confidence, reducing hesitation.
      familiar: 1.3
    },
    time_pressure: %{
      # Urgency creates stress, amplifying hesitation as decisions become rushed.
      urgent: 0.5,
      # A relaxed pace allows for thorough analysis, reducing hesitation.
      relaxed: 1.4,
      # Baseline
      moderate: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :hesitation,
    base_strength: 70,
    description: """
    Hesitation embodies a cautious approach to decision-making, characterized by thorough analysis and avoidance of hasty judgments.
    It influences behaviors by promoting detailed consideration and often results in prolonged deliberation and avoidance of risks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.PatternRecognition,
      PrismaticTraits.Cognitive.AbstractThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Cognitive.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :information_processing,
      :problem_solving,
      :strategic_planning
    ],
    prompt_instructions: """
    Express hesitation through a thoughtful and analytical perspective.

    Specifically:
    - Use a reflective tone, maintaining a balance between caution and clarity
    - Choose language that emphasizes possibility and consideration
    - Frame discussions from a perspective of careful evaluation
    - Express emotions subtly, focusing on introspection
    - Approach interactions with a focus on understanding and exploration
    """,
    state: [
      decision_making: 0.7,
      risk_assessment: 0.8,
      information_processing: 0.75,
      problem_solving: 0.6,
      strategic_planning: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Hesitation{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Hesitation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Hesitation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts confidence, reducing hesitation and improving decision-making agility.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        risk_assessment: min(1.0, state.risk_assessment + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases caution, heightening hesitation and slowing decision processes.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        information_processing: max(0.2, state.information_processing - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_constraint}) do
    # Time constraints increase stress, leading to higher hesitation and potential decision paralysis.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.2),
        strategic_planning: max(0.2, state.strategic_planning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_context}) do
    # Familiar contexts provide security, reducing over-cautiousness and fostering more fluid decision-making.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Hesitation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Hesitation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    risk_assessment = Map.get(state, :risk_assessment, 0.8)

    """
    Convey hesitation by emphasizing careful consideration and thorough analysis.

    Specifically:
    - Approach decision-making with a focus on detailed evaluation
    - Highlight potential risks and benefits with precision
    - Use language that reflects thoughtful deliberation and caution
    - Encourage open-ended exploration of possibilities
    - Maintain a neutral tone to balance caution with openness
    """
  end
end

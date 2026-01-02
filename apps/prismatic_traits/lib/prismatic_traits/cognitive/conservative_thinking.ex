defmodule PrismaticTraits.Cognitive.ConservativeThinking do
  @moduledoc """
  ConservativeThinking trait implementation representing a preference for traditional approaches and cautious decision-making.

  This trait reflects a tendency toward stability, risk aversion, and adherence to established methods and influences decision-making processes, problem-solving strategies, and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `interpersonal_dynamics` - Interpersonal dynamics (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          risk_assessment: float(),
          communication_style: float(),
          interpersonal_dynamics: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the comfort with familiar and trusted methods.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause the individual to become even more cautious.
      negative: 0.9,
      # In conflict, this trait leads to withdrawal or reliance on traditional solutions.
      conflict: 0.7
    },
    decision_environment: %{
      # In stable environments, this trait thrives, enhancing confidence in decisions.
      stable: 1.3,
      # Uncertainty reduces confidence, leading to hesitation and reliance on norms.
      uncertain: 0.8,
      # Innovative settings may cause discomfort and resistance to change.
      innovative: 0.6,
      # Traditional settings enhance comfort and decision efficacy.
      traditional: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :conservative_thinking,
    base_strength: 70,
    description: """
    ConservativeThinking embodies a preference for familiar, risk-averse, and traditional approaches to problem-solving. 
    Individuals with this trait often exhibit careful decision-making, favor established methods, and may resist sudden changes.
    They tend to communicate in a measured, deliberate style, often relying on evidence and precedent to support their viewpoints.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.PracticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :risk_assessment,
      :communication_style,
      :interpersonal_dynamics
    ],
    prompt_instructions: """
    Express conservative_thinking with a focus on stability and caution.

    Specifically:
    - Use a formal and measured tone to convey messages
    - Choose language that emphasizes tradition and reliability
    - Frame discussions within the context of experience and precedent
    - Display restrained emotional expression to maintain composure
    - Approach interactions with a preference for order and predictability
    """,
    state: [
      decision_making: 0.75,
      problem_solving: 0.8,
      risk_assessment: 0.85,
      communication_style: 0.7,
      interpersonal_dynamics: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ConservativeThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ConservativeThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConservativeThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence in traditional methods, enhancing decision-making and problem-solving.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause a retreat to more conservative tactics, reducing risk assessment.
    %__MODULE__{
      state
      | risk_assessment: max(0.5, state.risk_assessment - 0.1),
        communication_style: max(0.6, state.communication_style - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase stress, possibly leading to more pronounced conservative behavior.
    %__MODULE__{
      state
      | interpersonal_dynamics: max(0.5, state.interpersonal_dynamics - 0.1),
        problem_solving: max(0.6, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stable_environment}) do
    # A stable environment enhances all aspects of conservative thinking, boosting overall trait expression.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ConservativeThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ConservativeThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    risk_assessment = Map.get(state, :risk_assessment, 0.7)
    _communication_style = Map.get(state, :communication_style, 0.6)
    _interpersonal_dynamics = Map.get(state, :interpersonal_dynamics, 0.6)

    """
    Express conservative_thinking by emphasizing cautious and methodical approaches.

    Specifically:
    - Prioritize careful decision-making with a focus on minimizing risks
    - Rely on established patterns and precedents to inform your actions
    - Maintain a steady and composed demeanor, especially in uncertain situations
    - Use language that underscores stability and long-term reliability
    - Navigate interactions with a preference for order and predictability
    """
  end
end

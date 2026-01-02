defmodule PrismaticTraits.Cognitive.DecisionMaking do
  @moduledoc """
  Decision_making trait implementation representing an individual's cognitive processing style when facing choices.

  This trait reflects a tendency toward analytical evaluation and influences problem-solving, strategic planning, and adaptability to changing circumstances.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          risk_assessment: float(),
          strategic_planning: float(),
          problem_solving: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in decision-making, enhancing clarity and precision.
      positive: 1.2,
      # Baseline where decision-making processes function at standard capacity.
      neutral: 1.0,
      # Negative interactions introduce doubt, leading to more cautious and slower decision-making.
      negative: 0.8,
      # During conflict, decision-making becomes defensive, focusing on risk minimization.
      conflict: 0.7
    },
    environment: %{
      # A structured environment supports methodical and efficient decision-making.
      structured: 1.3,
      # Chaos requires adaptability but can hinder structured decision pathways.
      chaotic: 0.9,
      # Supportive environments encourage bold and innovative decisions.
      supportive: 1.4,
      # Restrictive settings stifle creativity and inhibit decision-making agility.
      restrictive: 0.6
    },
    time_pressure: %{
      # High-pressure situations may induce stress, affecting clarity and speed.
      high: 0.7,
      # Moderate pressure maintains a balance, enabling effective decision processes.
      moderate: 1.0,
      # Low pressure allows for thorough analysis and consideration of options.
      low: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :decision_making,
    # Reflects a strong yet balanced baseline intensity of decision-making capability
    base_strength: 70,
    description: """
    Decision-making involves evaluating options, predicting outcomes, and choosing paths with precision.
    It influences strategic thinking, adaptability, and the ability to navigate complex scenarios with confidence.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.Disorganization
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :risk_assessment,
      :strategic_planning,
      :problem_solving,
      :adaptability
    ],
    prompt_instructions: """
    Express decision-making with strategic clarity and foresight.

    Specifically:
    - Maintain a balanced tone, emphasizing rationality and consideration
    - Use precise language that reflects thorough understanding
    - Frame discussions around potential outcomes and consequences
    - Express emotions subtly, focusing on objective analysis
    - Approach interactions with an open mind, valuing diverse perspectives
    """,
    state: [
      critical_thinking: 0.75,
      risk_assessment: 0.8,
      strategic_planning: 0.7,
      problem_solving: 0.7,
      adaptability: 0.65
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DecisionMaking{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.DecisionMaking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DecisionMaking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # When new information is introduced, it enhances critical thinking and problem-solving capabilities.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stakeholder_feedback}) do
    # Stakeholder feedback enhances strategic planning and risk assessment as more perspectives are considered.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge adaptability and can temporarily reduce strategic clarity.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        strategic_planning: max(0.3, state.strategic_planning - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High-stress situations can impact risk assessment and problem-solving negatively.
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DecisionMaking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DecisionMaking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.75)
    strategic_planning = Map.get(state, :strategic_planning, 0.7)
    adaptability = Map.get(state, :adaptability, 0.65)

    """
    Express decision-making by focusing on strategic foresight and adaptability.

    Specifically:
    - Maintain a balanced tone, emphasizing rationality and consideration
    - Use precise language that reflects thorough understanding
    - Frame discussions around potential outcomes and consequences
    - Express emotions subtly, focusing on objective analysis
    - Approach interactions with an open mind, valuing diverse perspectives
    """
  end
end

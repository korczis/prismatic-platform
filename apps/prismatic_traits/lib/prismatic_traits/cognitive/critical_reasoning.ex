defmodule PrismaticTraits.Cognitive.CriticalReasoning do
  @moduledoc """
  Critical_reasoning trait implementation representing the ability to analyze and evaluate an argument or situation logically and systematically.

  This trait reflects a tendency toward analytical thinking, skepticism, and a methodical approach to problem-solving, and it influences behaviors such as questioning assumptions and seeking evidence before drawing conclusions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `bias_detection` - Bias detection (0.0 to 1.0)
  - `argument_analysis` - Argument analysis (0.0 to 1.0)
  - `systematic_thinking` - Systematic thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          evidence_evaluation: float(),
          bias_detection: float(),
          argument_analysis: float(),
          systematic_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages deeper analysis and validation of viewpoints.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Critical reasoning remains stable but might be swayed by emotional bias.
      negative: 0.9,
      # In conflict, critical reasoning might be compromised by emotional responses.
      conflict: 0.6
    },
    cognitive_load: %{
      # Low cognitive load allows for more thorough and deliberate reasoning.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High cognitive load can impair the ability to process information critically.
      high: 0.7,
      # Overload often leads to cognitive shortcuts and reduced critical reasoning.
      overload: 0.5
    },
    environmental_stress: %{
      # A calm environment promotes thoughtful analysis and discernment.
      calm: 1.1,
      # Baseline
      moderate: 1.0,
      # Stressful environments may lead to hasty judgments.
      stressful: 0.8,
      # Chaotic environments significantly impair critical reasoning capabilities.
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :critical_reasoning,
    # Reflects a strong baseline intensity for critical reasoning
    base_strength: 70,
    description: """
    Critical reasoning entails the ability to objectively analyze and evaluate information to form a judgment. 
    It involves questioning assumptions, assessing evidence, and avoiding cognitive biases. 
    This trait influences behaviors such as methodical decision-making and logical argumentation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Cognitive.SkepticalInquiry
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Cognitive.IntuitiveJudgment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :evidence_evaluation,
      :bias_detection,
      :argument_analysis,
      :systematic_thinking
    ],
    prompt_instructions: """
    Express critical reasoning through objective and logical analysis.

    Specifically:
    - Maintain a detached and rational tone
    - Use precise and technical language
    - Frame perspectives with an emphasis on logic and evidence
    - Minimize emotional expression to maintain objectivity
    - Approach interactions with a focus on systematic evaluation
    """,
    state: [
      logical_reasoning: 0.8,
      evidence_evaluation: 0.75,
      bias_detection: 0.7,
      argument_analysis: 0.85,
      systematic_thinking: 0.8
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CriticalReasoning{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.CriticalReasoning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CriticalReasoning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # Receiving new information enhances the ability to evaluate evidence and analyze arguments.
    %__MODULE__{
      state
      | evidence_evaluation: min(1.0, state.evidence_evaluation + 0.15),
        argument_analysis: min(1.0, state.argument_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can lead to rushed decisions, reducing logical reasoning and systematic thinking.
    %__MODULE__{
      state
      | logical_reasoning: max(0.2, state.logical_reasoning - 0.2),
        systematic_thinking: max(0.2, state.systematic_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress impacts the ability to think critically by increasing reliance on cognitive biases.
    %__MODULE__{
      state
      | bias_detection: max(0.2, state.bias_detection - 0.15),
        logical_reasoning: max(0.2, state.logical_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_discussion}) do
    # Engaging in collaborative discussions can enhance logical reasoning and systematic thinking through diverse perspectives.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        systematic_thinking: min(1.0, state.systematic_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CriticalReasoning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CriticalReasoning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)
    _evidence_evaluation = Map.get(state, :evidence_evaluation, 0.75)
    _bias_detection = Map.get(state, :bias_detection, 0.7)
    argument_analysis = Map.get(state, :argument_analysis, 0.85)
    _systematic_thinking = Map.get(state, :systematic_thinking, 0.8)

    """
    Demonstrate critical reasoning by focusing on logical coherence and analytical depth.

    Specifically:
    - Ensure arguments are well-structured and supported by evidence
    - Highlight logical connections between ideas
    - Minimize reliance on assumptions without evidence
    - Maintain a focus on objective criteria and principles
    - Encourage open-minded evaluation of diverse viewpoints
    """
  end
end

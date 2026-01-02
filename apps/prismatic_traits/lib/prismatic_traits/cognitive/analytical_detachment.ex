defmodule PrismaticTraits.Cognitive.AnalyticalDetachment do
  @moduledoc """
  Analytical_detachment trait implementation representing a mindset focused on dispassionate analysis and objective evaluation.

  This trait reflects a tendency toward rational thinking, logical reasoning, and influences responses that prioritize objective truth over emotional considerations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `systematic_evaluation` - Systematic evaluation (0.0 to 1.0)
  - `objective_analysis` - Objective analysis (0.0 to 1.0)
  - `bias_detection` - Bias detection (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          critical_thinking: float(),
          systematic_evaluation: float(),
          objective_analysis: float(),
          bias_detection: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances objectivity, allowing for clear and rational communication.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait maintains a level of detachment, minimizing emotional bias.
      negative: 0.8,
      # During conflict, this trait can become overly detached, potentially leading to a lack of empathy.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage the analytical aspect of this trait.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks stimulate deeper analytical processes and enhance detachment.
      complex: 1.3,
      # In chaotic situations, this trait may struggle to maintain focus and clarity.
      chaotic: 0.6
    },
    social_context: %{
      # Solitary environments enhance focus and analytical detachment.
      solitary: 1.2,
      # Baseline for typical small group interactions.
      small_group: 1.0,
      # Large groups can dilute focus and make detachment harder to maintain.
      large_group: 0.8,
      # Public speaking requires balancing detachment with engagement.
      public_speaking: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_detachment,
    base_strength: 70,
    description: """
    Analytical detachment represents a cognitive style that prioritizes logical analysis and objective evaluation over emotional influence.
    It influences behaviors that are systematic, data-driven, and focused on unbiased assessment of information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.SystematicProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Social.CharismaticEngagement
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :critical_thinking,
      :systematic_evaluation,
      :objective_analysis,
      :bias_detection
    ],
    prompt_instructions: """
    Analytical detachment should be expressed with a focus on rationality and objectivity.

    Specifically:
    - Use precise and formal language
    - Avoid emotional or subjective expressions
    - Frame discussions in terms of facts and evidence
    - Maintain a neutral and impartial tone
    - Approach interactions with a calm and measured demeanor
    """,
    state: [
      logical_reasoning: 0.8,
      critical_thinking: 0.75,
      systematic_evaluation: 0.7,
      objective_analysis: 0.85,
      bias_detection: 0.8
    ]

  @impl true
@doc """
Handles the complex_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalDetachment{}
    iex> event = %{type: :complex_task}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalDetachment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalDetachment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do

    # Complex tasks engage analytical processes, enhancing logical reasoning and systematic evaluation.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        systematic_evaluation: min(1.0, state.systematic_evaluation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_challenge}) do
    # Emotional challenges can disrupt objective analysis, decreasing bias detection and critical thinking.
    %__MODULE__{
      state
      | bias_detection: max(0.2, state.bias_detection - 0.2),
        critical_thinking: max(0.2, state.critical_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_discussion}) do
    # Group discussions may challenge detachment, slightly reducing systematic evaluation.
    %__MODULE__{
      state
      | systematic_evaluation: max(0.2, state.systematic_evaluation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_reflection}) do
    # Solitary reflection enhances logical reasoning and objective analysis.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        objective_analysis: min(1.0, state.objective_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalDetachment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalDetachment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)
    _systematic_evaluation = Map.get(state, :systematic_evaluation, 0.7)
    _objective_analysis = Map.get(state, :objective_analysis, 0.85)

    """
    Express analytical_detachment by prioritizing logic and objective analysis.

    Specifically:
    - Use formal language and precise terminology
    - Avoid emotional language or subjective opinions
    - Focus on evidence and factual information
    - Maintain a balanced and neutral tone
    - Approach all interactions with a calm demeanor
    """
  end
end

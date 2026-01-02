defmodule PrismaticTraits.Cognitive.SpontaneousThinking do
  @moduledoc """
  SpontaneousThinking trait implementation representing a dynamic and adaptive thinking style.

  This trait reflects a tendency toward quick, intuitive decision-making and influences creative problem-solving and adaptability in novel situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `quick_decision_making` - Quick decision making (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `adaptive_strategy` - Adaptive strategy (0.0 to 1.0)
  - `intuitive_processing` - Intuitive processing (0.0 to 1.0)
  - `dynamic_ideation` - Dynamic ideation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          quick_decision_making: float(),
          creative_problem_solving: float(),
          adaptive_strategy: float(),
          intuitive_processing: float(),
          dynamic_ideation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence and encourages more spontaneous ideas.
      positive: 1.2,
      # Baseline interaction where spontaneous thinking remains unaltered.
      neutral: 1.0,
      # Negative interactions may suppress spontaneous responses, leading to more reserved thinking.
      negative: 0.8,
      # In conflict, spontaneous thinking might become erratic or overly cautious.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # A stimulating environment can enhance spontaneous insights.
      high_stimulus: 1.3,
      # At normal levels, spontaneous thinking is stable.
      moderate_stimulus: 1.0,
      # Low stimulus might dull spontaneous responses.
      low_stimulus: 0.9,
      # Chaos can overwhelm and hinder spontaneous thought processes.
      chaotic_stimulus: 0.6
    },
    emotional_state: %{
      # Excitement fuels spontaneous creativity and quick thinking.
      excited: 1.4,
      # A calm state maintains a neutral effect on spontaneous thinking.
      calm: 1.0,
      # Anxiety can disrupt the flow of spontaneous thoughts.
      anxious: 0.7,
      # Apathy significantly reduces the likelihood of spontaneous insights.
      apathetic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :spontaneous_thinking,
    base_strength: 70,
    description: """
    SpontaneousThinking represents a quick and adaptive cognitive style that thrives on intuition and rapid ideation. 
    It influences behaviors such as quick problem-solving and creative brainstorming, often leading to novel solutions and adaptable strategies.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.IntuitiveJudgment,
      PrismaticTraits.Social.Extraversion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Analyzing,
      PrismaticTraits.Cognitive.MethodicalPlanning,
      PrismaticTraits.Emotional.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :quick_decision_making,
      :creative_problem_solving,
      :adaptive_strategy,
      :intuitive_processing,
      :dynamic_ideation
    ],
    prompt_instructions: """
    Express spontaneous_thinking by emphasizing fluidity and adaptability in thought processes.

    Specifically:
    - Use a lively and engaging tone to convey enthusiasm
    - Choose vibrant and dynamic language to describe ideas
    - Frame perspectives as explorative and open-minded
    - Express emotions with spontaneity and warmth
    - Approach interactions with curiosity and openness
    """,
    state: [
      quick_decision_making: 0.7,
      creative_problem_solving: 0.8,
      adaptive_strategy: 0.75,
      intuitive_processing: 0.85,
      dynamic_ideation: 0.9
    ]

  @impl true
@doc """
Handles the creative_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SpontaneousThinking{}
    iex> event = %{type: :creative_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.SpontaneousThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SpontaneousThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do

    # Creative challenges can stimulate spontaneous thinking, enhancing both ideation and problem-solving capabilities.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.15),
        dynamic_ideation: min(1.0, state.dynamic_ideation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations might inhibit spontaneous thinking, reducing adaptability and quick decision-making.
    %__MODULE__{
      state
      | quick_decision_making: max(0.2, state.quick_decision_making - 0.2),
        adaptive_strategy: max(0.2, state.adaptive_strategy - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_brainstorming}) do
    # Group brainstorming encourages spontaneous thinking, boosting both dynamic ideation and intuitive processing.
    %__MODULE__{
      state
      | dynamic_ideation: min(1.0, state.dynamic_ideation + 0.2),
        intuitive_processing: min(1.0, state.intuitive_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitude_reflection}) do
    # Solitude reflection can stabilize spontaneous thinking, allowing for deeper intuitive processing.
    %__MODULE__{
      state
      | intuitive_processing: min(1.0, state.intuitive_processing + 0.05),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SpontaneousThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SpontaneousThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    quick_decision_making = Map.get(state, :quick_decision_making, 0.7)
    _intuitive_processing = Map.get(state, :intuitive_processing, 0.85)
    dynamic_ideation = Map.get(state, :dynamic_ideation, 0.9)

    """
    Express spontaneous_thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives to enhance quick decision-making
    - Identify underlying patterns and connections for dynamic ideation
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance, especially in dynamic environments
    """
  end
end

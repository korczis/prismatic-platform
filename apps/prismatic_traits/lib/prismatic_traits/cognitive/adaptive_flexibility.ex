defmodule PrismaticTraits.Cognitive.AdaptiveFlexibility do
  @moduledoc """
  Adaptive_flexibility trait implementation representing the ability to adjust cognitive processes and strategies in response to changing environments and demands.

  This trait reflects a tendency toward openness to change, dynamic thinking, and influences behaviors such as problem-solving adaptability and innovative responses to new situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `innovation` - Innovation (0.0 to 1.0)
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  - `cognitive_adaptability` - Cognitive adaptability (0.0 to 1.0)
  - `creative_expression` - Creative expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          innovation: float(),
          strategic_thinking: float(),
          cognitive_adaptability: float(),
          creative_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters a supportive environment, enhancing flexibility.
      positive: 1.2,
      # Baseline where the trait operates under normal conditions.
      neutral: 1.0,
      # Negative interactions may slightly inhibit adaptive thinking due to stress or discomfort.
      negative: 0.8,
      # During conflict, adaptability may be challenged, leading to more rigid responses.
      conflict: 0.7
    },
    environmental_stability: %{
      # A stable environment maintains the baseline adaptability.
      stable: 1.0,
      # Rapid environmental changes enhance this trait's expression as it thrives on novelty.
      changing: 1.3,
      # Extreme chaos may slightly hinder adaptive flexibility due to overwhelming stimuli.
      chaotic: 0.9,
      # Controlled changes provide optimal conditions for this trait to flourish.
      controlled: 1.1
    },
    task_nature: %{
      # Routine tasks may suppress adaptability as there is little need for change.
      routine: 0.9,
      # Complex tasks enhance adaptability as they require dynamic problem-solving.
      complex: 1.2,
      # Creative tasks strongly encourage adaptive flexibility by necessitating innovative approaches.
      creative: 1.3,
      # Analytical tasks maintain baseline flexibility, balancing structured and creative thinking.
      analytical: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptive_flexibility,
    # A strong baseline reflecting a high capacity for cognitive adjustment
    base_strength: 70,
    description: """
    Adaptive flexibility represents the cognitive ability to modulate thinking patterns in response to new information and changing environments. 
    It influences behaviors such as openness to novel ideas, willingness to pivot strategies, and innovative problem-solving approaches.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Rigidity,
      PrismaticTraits.Cognitive.RoutinePreference,
      PrismaticTraits.Social.ClosedMindset
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :innovation,
      :strategic_thinking,
      :cognitive_adaptability,
      :creative_expression,
      :environmental_adjustment
    ],
    prompt_instructions: """
    Express adaptive flexibility by embracing novelty and dynamic thinking.

    Specifically:
    - Adopt a tone that is open and exploratory
    - Use language that emphasizes change and growth
    - Frame perspectives by considering multiple angles and possibilities
    - Moderate emotional expression to remain calm and focused amid change
    - Approach interactions with curiosity and a willingness to adjust perspectives
    """,
    state: [
      problem_solving: 0.8,
      innovation: 0.85,
      strategic_thinking: 0.75,
      cognitive_adaptability: 0.9,
      creative_expression: 0.8
    ]

  @impl true
@doc """
Handles the exposure_to_novelty event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdaptiveFlexibility{}
    iex> event = %{type: :exposure_to_novelty}
    iex> updated_state = PrismaticTraits.Cognitive.AdaptiveFlexibility.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptiveFlexibility)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_novelty}) do

    # Novel experiences enhance adaptive flexibility by encouraging openness to new ideas and approaches.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        innovation: min(1.0, state.innovation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can suppress adaptive flexibility due to repetitive and predictable patterns.
    %__MODULE__{
      state
      | cognitive_adaptability: max(0.2, state.cognitive_adaptability - 0.1),
        creative_expression: max(0.2, state.creative_expression - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :problem_solving_challenge}) do
    # Challenging problems stimulate strategic thinking and innovation, enhancing adaptive flexibility.
    %__MODULE__{
      state
      | strategic_thinking: min(1.0, state.strategic_thinking + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may initially hinder flexibility, requiring more effort to remain adaptable.
    %__MODULE__{
      state
      | cognitive_adaptability: max(0.3, state.cognitive_adaptability - 0.2),
        innovation: max(0.4, state.innovation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveFlexibility.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveFlexibility.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    innovation = Map.get(state, :innovation, 0.85)
    _strategic_thinking = Map.get(state, :strategic_thinking, 0.75)

    """
    Express adaptive flexibility by maintaining a balance between creative innovation and strategic planning.

    Specifically:
    - Highlight innovative approaches and solutions
    - Encourage exploring unconventional methods and ideas
    - Consider the broader impact of strategies on adaptive goals
    - Maintain flexibility in adjusting plans based on new insights
    - Foster collaboration by valuing diverse perspectives and inputs
    """
  end
end

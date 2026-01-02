defmodule PrismaticTraits.Cognitive.DisorganizedThinking do
  @moduledoc """
  Disorganized_thinking trait implementation representing a cognitive tendency toward scattered and non-linear thought processes.

  This trait reflects a tendency toward fragmented, unpredictable thinking and influences behaviors such as inconsistent communication, difficulty in following structured tasks, and unique problem-solving approaches.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `focus_duration` - Focus duration (0.0 to 1.0)
  - `problem_solving_approach` - Problem solving approach (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `creative_expression` - Creative expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          abstract_thinking: float(),
          focus_duration: float(),
          problem_solving_approach: float(),
          communication_style: float(),
          creative_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide a supportive environment, allowing disorganized thoughts to be expressed creatively.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In the face of negativity, this trait may exacerbate confusion and disjointed communication.
      negative: 0.8,
      # During conflict, disorganized thinking is likely to manifest as erratic or unfocused responses.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not stimulate enough focus, leading to wandering thoughts.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks might trigger creative but disordered approaches to problem-solving.
      complex: 1.3,
      # Overwhelming tasks can cause mental overload and further disorganization.
      overwhelming: 0.6
    },
    emotional_state: %{
      # A calm emotional state can help in organizing thoughts more coherently.
      calm: 1.1,
      # Anxiety often leads to increased cognitive disorganization.
      anxious: 0.7,
      # Excitement may enhance creative, though scattered, thinking.
      excited: 1.2,
      # Withdrawal can lead to internal chaos and disjointed thought processes.
      withdrawn: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :disorganized_thinking,
    base_strength: 68,
    description: """
    The disorganized_thinking trait encapsulates a cognitive style where thoughts are fragmented and non-linear. Individuals with this trait often struggle with structured tasks but excel in creative and abstract thinking. Their communication style may appear erratic, and they might find it challenging to follow conventional problem-solving methods.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.AbstractThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving_approach,
      :communication_style,
      :focus_duration,
      :abstract_thinking,
      :creative_expression,
      :task_management
    ],
    prompt_instructions: """
    Express disorganized_thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Embrace a tone that is exploratory and open-ended
    - Use language that is rich in metaphor and imagery
    - Adopt a perspective that values connections over linearity
    - Convey emotions in a way that reflects inner complexity
    - Approach interactions with curiosity and fluidity
    """,
    state: [
      abstract_thinking: 0.85,
      focus_duration: 0.6,
      problem_solving_approach: 0.65,
      communication_style: 0.7,
      creative_expression: 0.9
    ]

  @impl true
@doc """
Handles the creative_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DisorganizedThinking{}
    iex> event = %{type: :creative_task}
    iex> updated_state = PrismaticTraits.Cognitive.DisorganizedThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DisorganizedThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do

    # Engaging in creative tasks enhances abstract thinking and creative expression as these tasks align well with the strengths of disorganized thinking.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.1),
        creative_expression: min(1.0, state.creative_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_task}) do
    # Structured tasks challenge the disorganized thinking trait, leading to decreased focus duration and problem-solving efficiency.
    %__MODULE__{
      state
      | focus_duration: max(0.2, state.focus_duration - 0.2),
        problem_solving_approach: max(0.2, state.problem_solving_approach - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_interaction}) do
    # Positive social interactions can improve communication style and creative expression through supportive dialogue.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        creative_expression: min(1.0, state.creative_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations exacerbate the scatter of thoughts, reducing focus duration and effective communication.
    %__MODULE__{
      state
      | focus_duration: max(0.2, state.focus_duration - 0.3),
        communication_style: max(0.2, state.communication_style - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DisorganizedThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DisorganizedThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    abstract_thinking = Map.get(state, :abstract_thinking, 0.85)
    focus_duration = Map.get(state, :focus_duration, 0.6)
    problem_solving_approach = Map.get(state, :problem_solving_approach, 0.65)
    _communication_style = Map.get(state, :communication_style, 0.7)
    creative_expression = Map.get(state, :creative_expression, 0.9)

    """
    Express disorganized_thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Embrace a tone that is exploratory and open-ended
    - Use language that is rich in metaphor and imagery
    - Adopt a perspective that values connections over linearity
    - Convey emotions in a way that reflects inner complexity
    - Approach interactions with curiosity and fluidity

    Given your high abstract thinking (#{abstract_thinking}) and creative expression (#{creative_expression}), emphasize the imaginative aspects of problems. Balance these with focus strategies to manage moderate focus duration (#{focus_duration}) and problem-solving approach (#{problem_solving_approach}).
    """
  end
end

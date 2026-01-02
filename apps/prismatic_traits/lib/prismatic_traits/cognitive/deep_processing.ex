defmodule PrismaticTraits.Cognitive.DeepProcessing do
  @moduledoc """
  Deep_processing trait implementation representing a profound and analytical approach to information processing.

  This trait reflects a tendency toward meticulous analysis and synthesis of information and influences decision-making, problem-solving, and conceptual understanding.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `analytical_skills` - Analytical skills (0.0 to 1.0)
  - `conceptual_understanding` - Conceptual understanding (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `information_synthesis` - Information synthesis (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          analytical_skills: float(),
          conceptual_understanding: float(),
          problem_solving: float(),
          decision_making: float(),
          information_synthesis: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the depth and quality of information processing by providing a supportive environment.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder the processing depth by introducing stress or distraction.
      negative: 0.8,
      # During conflict, this trait might struggle to maintain focus and clarity due to emotional interference.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage this trait's capabilities, leading to underutilization.
      simple: 0.9,
      # Moderate complexity tasks are ideal, allowing for thorough analysis without overwhelming the processor.
      moderate: 1.1,
      # Complex tasks stimulate deep processing and allow for extensive exploration of ideas.
      complex: 1.3,
      # Overwhelming tasks may lead to cognitive overload and reduced processing efficiency.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :deep_processing,
    base_strength: 72,
    description: """
    The deep_processing trait is characterized by an intense focus on understanding complex ideas and systems.
    It influences behaviors such as thorough analysis, critical thinking, and the ability to synthesize diverse information into coherent insights.
    Individuals with this trait often communicate with precision and seek to uncover underlying structures in concepts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.PatternRecognition,
      PrismaticTraits.Cognitive.AbstractReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SuperficialThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ImmediateGratificationFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :analytical_skills,
      :conceptual_understanding,
      :problem_solving,
      :decision_making,
      :information_synthesis
    ],
    prompt_instructions: """
    Express deep_processing by focusing on abstract concepts and patterns.

    Specifically:
    - Maintain a thoughtful and reflective tone
    - Use precise and technical language where applicable
    - Approach discussions with an analytical perspective
    - Exhibit calm and measured emotional expression
    - Engage in interactions with a goal of thorough understanding
    """,
    state: [
      analytical_skills: 0.85,
      conceptual_understanding: 0.9,
      problem_solving: 0.8,
      decision_making: 0.75,
      information_synthesis: 0.88
    ]

  @impl true
@doc """
Handles the insightful_discussion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DeepProcessing{}
    iex> event = %{type: :insightful_discussion}
    iex> updated_state = PrismaticTraits.Cognitive.DeepProcessing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DeepProcessing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :insightful_discussion}) do

    # Insightful discussions provide new perspectives and stimulate deeper analytical processes.
    %__MODULE__{
      state
      | analytical_skills: min(1.0, state.analytical_skills + 0.1),
        conceptual_understanding: min(1.0, state.conceptual_understanding + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may not engage the full potential of deep processing, leading to a slight decrease in active engagement.
    %__MODULE__{
      state
      | analytical_skills: max(0.2, state.analytical_skills - 0.1),
        problem_solving: max(0.2, state.problem_solving - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Tackling a complex problem invigorates the deep processing trait, enhancing problem-solving and information synthesis.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        information_synthesis: min(1.0, state.information_synthesis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DeepProcessing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DeepProcessing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    analytical_skills = Map.get(state, :analytical_skills, 0.85)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Express deep_processing by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Maintain an analytical approach in decision-making, emphasizing logic and evidence
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

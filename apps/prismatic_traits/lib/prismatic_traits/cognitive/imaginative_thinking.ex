defmodule PrismaticTraits.Cognitive.ImaginativeThinking do
  @moduledoc """
  Imaginative_thinking trait implementation representing the ability to envision possibilities beyond the immediate and obvious.

  This trait reflects a tendency toward abstract thinking, creative problem-solving, and influences how individuals approach novel situations, brainstorm solutions, and communicate visionary ideas.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `visionary_communication` - Visionary communication (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `theoretical_exploration` - Theoretical exploration (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          visionary_communication: float(),
          abstract_reasoning: float(),
          pattern_recognition: float(),
          theoretical_exploration: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions foster a sense of freedom and creativity, enhancing imaginative capabilities.
      positive: 1.2,
      # Baseline where the imaginative thinking operates at its default strength.
      neutral: 1.0,
      # Negative interactions may dampen creativity, causing a cautious approach to imaginative thought.
      negative: 0.8,
      # Conflicts can stifle the open-mindedness required for imaginative thinking, reducing its effectiveness.
      conflict: 0.7
    },
    environment: %{
      # Environments rich in stimuli boost imaginative thinking by providing diverse inputs and inspiration.
      stimulating: 1.3,
      # Ordinary environments maintain the baseline level of imaginative thinking.
      mundane: 1.0,
      # Stressful environments can inhibit imaginative thinking, as focus shifts to immediate concerns.
      stressful: 0.6,
      # Flexible environments encourage experimentation and unconventional thinking, amplifying this trait.
      flexible: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :imaginative_thinking,
    base_strength: 70,
    description: """
    Imaginative Thinking is the cognitive ability to think beyond the present and obvious, envisioning new possibilities and abstract concepts.

    This trait influences behaviors such as creative problem-solving, innovative idea generation, and the ability to communicate complex visions with clarity and creativity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Social.CollaborativeMindset
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Social.Individualism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :visionary_communication,
      :abstract_reasoning,
      :pattern_recognition,
      :theoretical_exploration
    ],
    prompt_instructions: """
    Express imaginative thinking with a focus on abstract concepts and creative possibilities.

    Specifically:
    - Use a tone that is open and exploratory, inviting new ideas and perspectives.
    - Choose words that are descriptive and vivid, painting mental pictures for the audience.
    - Frame discussions with a future-oriented perspective, considering what could be rather than what is.
    - Convey emotions with enthusiasm and curiosity, encouraging a sense of wonder.
    - Approach interactions with flexibility, adapting to new ideas and feedback constructively.
    """,
    state: [
      creative_problem_solving: 0.8,
      visionary_communication: 0.7,
      abstract_reasoning: 0.75,
      pattern_recognition: 0.85,
      theoretical_exploration: 0.9
    ]

  @impl true
@doc """
Handles the inspiration_event event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ImaginativeThinking{}
    iex> event = %{type: :inspiration_event}
    iex> updated_state = PrismaticTraits.Cognitive.ImaginativeThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ImaginativeThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :inspiration_event}) do

    # An inspiration event boosts imaginative thinking by providing new insights and ideas.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.2),
        visionary_communication: min(1.0, state.visionary_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_event}) do
    # Stress events diminish imaginative thinking as focus shifts to immediate concerns.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.2, state.creative_problem_solving - 0.3),
        theoretical_exploration: max(0.2, state.theoretical_exploration - 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_event}) do
    # Collaborative events enhance imaginative thinking through shared ideas and perspectives.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        visionary_communication: min(1.0, state.visionary_communication + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_event}) do
    # Routine events may slightly reduce imaginative thinking due to lack of novelty.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.4, state.abstract_reasoning - 0.1),
        theoretical_exploration: max(0.5, state.theoretical_exploration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ImaginativeThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ImaginativeThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.75)
    visionary_communication = Map.get(state, :visionary_communication, 0.65)
    _abstract_reasoning = Map.get(state, :abstract_reasoning, 0.6)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.7)
    _theoretical_exploration = Map.get(state, :theoretical_exploration, 0.8)

    """
    Express imaginative thinking by emphasizing creative solutions and visionary ideas.

    Specifically:
    - Highlight creative problem-solving techniques that explore unconventional methods.
    - Communicate visions with clarity and enthusiasm, inspiring others to see new possibilities.
    - Maintain an open-ended approach to discussions, inviting further exploration and innovation.
    - Use language that evokes imagery and stimulates the imagination, creating a compelling narrative.
    - Foster an environment of curiosity and openness, encouraging collaborative exploration and idea sharing.
    """
  end
end

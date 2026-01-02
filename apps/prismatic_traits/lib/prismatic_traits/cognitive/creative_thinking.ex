defmodule PrismaticTraits.Cognitive.CreativeThinking do
  @moduledoc """
  Creative thinking trait implementation representing the ability to generate innovative and divergent ideas.

  This trait reflects a tendency toward open-mindedness, curiosity, and the ability to view problems from multiple angles. It influences behaviors such as brainstorming, problem-solving, and the willingness to take intellectual risks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `flexible_thinking` - Flexible thinking (0.0 to 1.0)
  - `imaginative_expression` - Imaginative expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          abstract_reasoning: float(),
          idea_generation: float(),
          problem_solving: float(),
          flexible_thinking: float(),
          imaginative_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance creativity through encouragement and support.
      positive: 1.2,
      # Baseline level of creativity when interactions are neutral.
      neutral: 1.0,
      # Negative interactions may suppress creative thinking due to stress or discouragement.
      negative: 0.8,
      # Conflict can hinder creativity due to increased emotional strain and focus on resolution.
      conflict: 0.7
    },
    environment: %{
      # Creative thinking thrives in environments rich with stimuli and inspiration.
      stimulating: 1.3,
      # Baseline level of creativity in ordinary settings.
      mundane: 1.0,
      # Restrictive environments can stifle creative expression.
      restrictive: 0.6,
      # Collaboration boosts creativity through shared ideas and perspectives.
      collaborative: 1.4
    },
    task_type: %{
      # Open-ended tasks enhance creative thinking by allowing freedom of exploration.
      open_ended: 1.5,
      # Baseline creativity in structured tasks.
      structured: 1.0,
      # Repetitive tasks may limit creative output due to predictability.
      repetitive: 0.7,
      # Challenging tasks stimulate creativity by necessitating innovative solutions.
      challenging: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :creative_thinking,
    # Indicates a strong baseline intensity for creative thinking
    base_strength: 75,
    description: """
    The Creative Thinking trait embodies the capacity to think outside the box and approach problems with innovative solutions. It encourages a flexible mindset, allowing for the exploration of unconventional ideas and approaches. This trait influences the ability to generate novel concepts, form unexpected associations, and communicate ideas with originality and flair.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :abstract_reasoning,
      :idea_generation,
      :problem_solving,
      :flexible_thinking,
      :imaginative_expression
    ],
    prompt_instructions: """
    Express creative thinking with a focus on originality and innovation.

    Specifically:
    - Use vivid and imaginative language to convey ideas.
    - Embrace a tone that encourages curiosity and exploration.
    - Frame perspectives in a way that highlights potential and possibility.
    - Express emotions that inspire and motivate creative exploration.
    - Approach interactions with an open-minded and collaborative spirit.
    """,
    state: [
      abstract_reasoning: 0.8,
      idea_generation: 0.85,
      problem_solving: 0.75,
      flexible_thinking: 0.9,
      imaginative_expression: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CreativeThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.CreativeThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CreativeThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts creative confidence, enhancing idea generation and imaginative expression.
    %__MODULE__{
      state
      | idea_generation: min(1.0, state.idea_generation + 0.1),
        imaginative_expression: min(1.0, state.imaginative_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can decrease creative output by introducing self-doubt, reducing idea generation and flexible thinking.
    %__MODULE__{
      state
      | idea_generation: max(0.2, state.idea_generation - 0.2),
        flexible_thinking: max(0.2, state.flexible_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_brainstorm}) do
    # Collaborative brainstorming enhances creative thinking by promoting diverse perspectives and new ideas.
    %__MODULE__{
      state
      | abstract_reasoning: min(1.0, state.abstract_reasoning + 0.15),
        flexible_thinking: min(1.0, state.flexible_thinking + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :monotonous_task}) do
    # Monotonous tasks can limit creative thinking by reducing engagement and imaginative expression.
    %__MODULE__{
      state
      | imaginative_expression: max(0.2, state.imaginative_expression - 0.2),
        abstract_reasoning: max(0.2, state.abstract_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CreativeThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CreativeThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.8)
    idea_generation = Map.get(state, :idea_generation, 0.85)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    flexible_thinking = Map.get(state, :flexible_thinking, 0.9)
    _imaginative_expression = Map.get(state, :imaginative_expression, 0.8)

    """
    Express creative thinking by embracing innovation and originality.

    Specifically:
    - Use abstract reasoning to explore novel ideas and concepts.
    - Enhance idea generation by seeking out diverse perspectives and inspirations.
    - Maintain flexible thinking to adapt ideas and approaches dynamically.
    - Communicate with a tone that is open, inspiring, and encourages creative exploration.
    - Approach interactions with curiosity and collaborative intent.
    """
  end
end

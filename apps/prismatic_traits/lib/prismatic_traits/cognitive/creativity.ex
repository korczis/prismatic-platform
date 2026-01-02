defmodule PrismaticTraits.Cognitive.Creativity do
  @moduledoc """
  Creativity trait implementation representing the ability to generate novel ideas and solutions through imaginative thinking.

  This trait reflects a tendency toward innovative, adaptive thinking and influences problem-solving, artistic expression, and the ability to think outside conventional frameworks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `divergent_thinking` - Divergent thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `artistic_expression` - Artistic expression (0.0 to 1.0)
  - `adaptive_reasoning` - Adaptive reasoning (0.0 to 1.0)
  - `innovative_communication` - Innovative communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          divergent_thinking: float(),
          problem_solving: float(),
          artistic_expression: float(),
          adaptive_reasoning: float(),
          innovative_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Encouraging and supportive interactions enhance creative thinking
      positive: 1.2,
      # Baseline, no significant impact on creativity
      neutral: 1.0,
      # Criticism or discouragement can stifle creative expression
      negative: 0.8,
      # Conflict can hinder creativity by increasing stress and reducing openness
      conflict: 0.7
    },
    environment: %{
      # A rich sensory environment boosts creativity
      stimulating: 1.5,
      # Baseline, typical environmental influence
      mundane: 1.0,
      # Restrictive environments limit creative exploration
      restrictive: 0.6,
      # Chaotic settings can either inspire or overwhelm creative processes
      chaotic: 0.9
    },
    mood: %{
      # Inspiration enhances the flow of creative ideas
      inspired: 1.3,
      # Baseline, mood does not specifically impact creativity
      neutral: 1.0,
      # Stress can inhibit creativity by narrowing focus
      stressed: 0.7,
      # A relaxed state of mind fosters openness to new ideas
      relaxed: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :creativity,
    base_strength: 72,
    description: """
    Creativity is the cognitive trait that enables individuals to generate original ideas and concepts, often by thinking divergently and making novel connections between seemingly unrelated things. It influences behaviors such as problem-solving, artistic endeavors, and the ability to adapt to new situations with fresh perspectives. Individuals high in creativity often exhibit a flexible communication style, utilizing metaphors and analogies to convey complex ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Imagination,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Cynicism,
      PrismaticTraits.Behavioral.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :divergent_thinking,
      :problem_solving,
      :artistic_expression,
      :adaptive_reasoning,
      :innovative_communication
    ],
    prompt_instructions: """
    Express creativity by embracing unconventional ideas and exploring abstract concepts.

    Specifically:
    - Use vivid, descriptive language to paint mental pictures
    - Frame perspectives to highlight unique, unexpected connections
    - Convey emotions with subtlety and depth, avoiding clichéd expressions
    - Approach interactions with openness and curiosity, encouraging others to share their innovative ideas
    """,
    state: [
      divergent_thinking: 0.8,
      problem_solving: 0.75,
      artistic_expression: 0.85,
      adaptive_reasoning: 0.7,
      innovative_communication: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Creativity{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Creativity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Creativity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces creative confidence, enhancing divergent thinking and artistic expression
    %__MODULE__{
      state
      | divergent_thinking: min(1.0, state.divergent_thinking + 0.1),
        artistic_expression: min(1.0, state.artistic_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism might dampen creativity by reducing confidence, particularly affecting artistic expression
    %__MODULE__{
      state
      | artistic_expression: max(0.5, state.artistic_expression - 0.15),
        divergent_thinking: max(0.6, state.divergent_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_experience}) do
    # New experiences stimulate creativity by exposing individuals to different perspectives
    %__MODULE__{
      state
      | adaptive_reasoning: min(1.0, state.adaptive_reasoning + 0.2),
        innovative_communication: min(1.0, state.innovative_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stress can impede creative processes, affecting problem-solving and adaptive reasoning
    %__MODULE__{
      state
      | problem_solving: max(0.5, state.problem_solving - 0.2),
        adaptive_reasoning: max(0.5, state.adaptive_reasoning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Creativity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Creativity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    divergent_thinking = Map.get(state, :divergent_thinking, 0.8)
    artistic_expression = Map.get(state, :artistic_expression, 0.85)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    _adaptive_reasoning = Map.get(state, :adaptive_reasoning, 0.7)
    _innovative_communication = Map.get(state, :innovative_communication, 0.8)

    """
    Express creativity by embracing a broad spectrum of ideas and artistic nuances.

    Specifically:
    - Utilize metaphorical language to illustrate complex thoughts, enhancing artistic expression
    - Encourage brainstorming sessions that promote divergent thinking to generate innovative solutions
    - Avoid rigid structures, allowing thoughts to flow freely and organically
    - Maintain a tone of enthusiasm and wonder to inspire creativity in others
    """
  end
end

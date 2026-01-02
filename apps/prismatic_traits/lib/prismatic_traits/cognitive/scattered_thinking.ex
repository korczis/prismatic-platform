defmodule PrismaticTraits.Cognitive.ScatteredThinking do
  @moduledoc """
  Scattered_thinking trait implementation representing a mind that frequently jumps between ideas and thoughts, often struggling to maintain focus on a single concept for extended periods.

  This trait reflects a tendency toward rapid idea generation, imaginative thinking, and difficulty in concentrating on one task for prolonged durations. It influences behaviors such as multitasking, creative problem-solving, and a preference for environments with varied stimuli.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `multitasking_ability` - Multitasking ability (0.0 to 1.0)
  - `abstract_conceptualization` - Abstract conceptualization (0.0 to 1.0)
  - `attention_span` - Attention span (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          idea_generation: float(),
          multitasking_ability: float(),
          abstract_conceptualization: float(),
          attention_span: float(),
          creative_problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides the scattered thinker with validation and encouragement, boosting creativity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to self-doubt and reduced ability to connect ideas.
      negative: 0.8,
      # Conflict can exacerbate the sense of being overwhelmed, causing further distraction and scattered thoughts.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow for brief focus bursts, promoting completion.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may lead to frustration as the mind wanders.
      complex: 0.9,
      # Chaotic environments can overwhelm and scatter focus even more.
      chaotic: 0.8
    },
    emotional_state: %{
      # A calm state supports clearer thinking and better idea synthesis.
      calm: 1.2,
      # Baseline
      neutral: 1.0,
      # Anxiety increases mental noise, making focused thought difficult.
      anxious: 0.7,
      # Excitement can enhance creativity but also lead to more scattered thoughts.
      excited: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :scattered_thinking,
    # Reflects the default intensity of scattered thinking in cognitive functions
    base_strength: 68,
    description: """
    Scattered thinking represents a cognitive style characterized by a rapid flow of ideas and thoughts, often causing difficulty in maintaining focus on a single task. Individuals with this trait tend to excel in environments that value creativity and innovation.
    This trait influences behaviors such as multitasking, sudden insight generation, and a preference for diverse and dynamic environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.MethodicalThinking,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :idea_generation,
      :multitasking_ability,
      :abstract_conceptualization,
      :attention_span,
      :creative_problem_solving
    ],
    prompt_instructions: """
    Express scattered thinking by embracing fluid and dynamic cognitive processing.

    Specifically:
    - Use spontaneous and imaginative language
    - Frame thoughts with a sense of curiosity and exploration
    - Allow for emotional expression that reflects enthusiasm or curiosity
    - Approach interactions with an open-ended, inquisitive style
    """,
    state: [
      idea_generation: 0.9,
      multitasking_ability: 0.8,
      abstract_conceptualization: 0.85,
      attention_span: 0.6,
      creative_problem_solving: 0.75
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ScatteredThinking{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.ScatteredThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ScatteredThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance cognitive flexibility, boosting idea generation and creative problem-solving.
    %__MODULE__{
      state
      | idea_generation: min(1.0, state.idea_generation + 0.1),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can dampen confidence, reducing multitasking ability and attention span.
    %__MODULE__{
      state
      | multitasking_ability: max(0.2, state.multitasking_ability - 0.1),
        attention_span: max(0.2, state.attention_span - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks might challenge a scattered thinker, decreasing attention span but potentially increasing abstract thinking.
    %__MODULE__{
      state
      | attention_span: max(0.2, state.attention_span - 0.1),
        abstract_conceptualization: min(1.0, state.abstract_conceptualization + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment}) do
    # Chaotic environments can overwhelm the cognitive processes, reducing both attention span and multitasking ability.
    %__MODULE__{
      state
      | attention_span: max(0.2, state.attention_span - 0.2),
        multitasking_ability: max(0.2, state.multitasking_ability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ScatteredThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ScatteredThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    idea_generation = Map.get(state, :idea_generation, 0.9)
    _multitasking_ability = Map.get(state, :multitasking_ability, 0.8)
    _abstract_conceptualization = Map.get(state, :abstract_conceptualization, 0.85)
    attention_span = Map.get(state, :attention_span, 0.6)
    _creative_problem_solving = Map.get(state, :creative_problem_solving, 0.75)

    """
    Express scattered thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, especially when idea generation is strong
    - Identify underlying patterns and connections, even if attention span is limited
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance, leveraging creative strengths
    """
  end
end

defmodule PrismaticTraits.Cognitive.AbstractThinking do
  @moduledoc """
  Abstract_thinking trait implementation representing the ability to process ideas that are complex and not immediately tangible.

  This trait reflects a tendency toward conceptualization and theoretical reasoning and influences problem-solving, adaptability to new information, and the ability to recognize patterns in diverse contexts.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `abstract_conceptualization` - Abstract conceptualization (0.0 to 1.0)
  - `divergent_thinking` - Divergent thinking (0.0 to 1.0)
  - `pattern_identification` - Pattern identification (0.0 to 1.0)
  - `theoretical_exploration` - Theoretical exploration (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          abstract_conceptualization: float(),
          divergent_thinking: float(),
          pattern_identification: float(),
          theoretical_exploration: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages innovative thought processes and openness to new ideas.
      positive: 1.2,
      # Baseline context where the trait operates under normal conditions.
      neutral: 1.0,
      # Negative interactions may hinder abstract thinking by causing distraction or stress.
      negative: 0.8,
      # During conflict, abstract thinkers may find it challenging to focus, impacting creativity and innovation.
      conflict: 0.7
    },
    environment: %{
      # Dynamic environments stimulate abstract thinking by presenting new challenges and opportunities.
      dynamic: 1.3,
      # A stable environment provides a sound base but may limit expansive thinking without new stimuli.
      stable: 1.0,
      # Chaotic settings can overwhelm and reduce the ability to think abstractly.
      chaotic: 0.9,
      # Restrictive environments significantly dampen abstract thinking due to lack of freedom and exploration.
      restrictive: 0.6
    },
    task_nature: %{
      # Creative tasks naturally enhance abstract thinking, allowing for exploration and imagination.
      creative: 1.4,
      # Routine tasks offer limited scope for abstract thinking, potentially leading to stagnation.
      routine: 0.9,
      # Analytical tasks can support abstract thinking but may restrict free-form ideation.
      analytical: 1.1,
      # Ambiguous tasks require abstract thinking to navigate uncertainty and develop novel solutions.
      ambiguous: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :abstract_thinking,
    base_strength: 70,
    description: """
    Abstract thinking involves the ability to understand complex concepts and ideas that are not directly observable. 
    It influences how individuals approach problem-solving, allowing them to think beyond the concrete and consider 
    broader implications, theoretical possibilities, and innovative solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.InnovativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.LiteralThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :pattern_recognition,
      :conceptualization,
      :theoretical_reasoning,
      :innovative_approach
    ],
    prompt_instructions: """
    Abstract thinking should be expressed through a lens of open-mindedness and exploration.

    Specifically:
    - Use imaginative and broad-ranging language
    - Frame concepts within a theoretical and future-oriented perspective
    - Express emotions subtly, focusing on curiosity and wonder
    - Approach interactions with a willingness to explore new ideas and connections
    """,
    state: [
      abstract_conceptualization: 0.8,
      divergent_thinking: 0.75,
      pattern_identification: 0.85,
      theoretical_exploration: 0.7
    ]

  @impl true
@doc """
Handles the engage_in_creative_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AbstractThinking{}
    iex> event = %{type: :engage_in_creative_task}
    iex> updated_state = PrismaticTraits.Cognitive.AbstractThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AbstractThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :engage_in_creative_task}) do

    # Engaging in a creative task enhances abstract conceptualization and divergent thinking
    %__MODULE__{
      state
      | abstract_conceptualization: min(1.0, state.abstract_conceptualization + 0.1),
        divergent_thinking: min(1.0, state.divergent_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_stress}) do
    # Stress can impede abstract thinking, reducing pattern identification and theoretical exploration
    %__MODULE__{
      state
      | pattern_identification: max(0.3, state.pattern_identification - 0.2),
        theoretical_exploration: max(0.3, state.theoretical_exploration - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :participate_in_discussion}) do
    # Participating in a discussion can enhance theoretical exploration and abstract conceptualization
    %__MODULE__{
      state
      | theoretical_exploration: min(1.0, state.theoretical_exploration + 0.15),
        abstract_conceptualization: min(1.0, state.abstract_conceptualization + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AbstractThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AbstractThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    abstract_conceptualization = Map.get(state, :abstract_conceptualization, 0.8)
    divergent_thinking = Map.get(state, :divergent_thinking, 0.75)
    _pattern_identification = Map.get(state, :pattern_identification, 0.85)
    _theoretical_exploration = Map.get(state, :theoretical_exploration, 0.7)

    """
    Express abstract_thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections with a high level of abstract_conceptualization
    - Encourage divergent thinking by exploring multiple potential solutions
    - Consider theoretical possibilities beyond concrete examples
    - Communicate ideas with clarity and nuance, adapting to the level of abstract_conceptualization and divergent_thinking present
    """
  end
end

defmodule PrismaticTraits.Cognitive.BigPictureThinking do
  @moduledoc """
  Big_picture_thinking trait implementation representing the ability to see overarching patterns and broader implications in complex scenarios.

  This trait reflects a tendency toward strategic foresight and influences decision-making by prioritizing long-term goals over immediate concerns.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_vision` - Strategic vision (0.0 to 1.0)
  - `conceptual_synthesis` - Conceptual synthesis (0.0 to 1.0)
  - `long_term_planning` - Long term planning (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_vision: float(),
          conceptual_synthesis: float(),
          long_term_planning: float(),
          pattern_recognition: float(),
          abstract_reasoning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Encourages broader perspective and strategic insight
      positive: 1.2,
      # Baseline with standard trait activation
      neutral: 1.0,
      # May cause narrowing of focus under stress or criticism
      negative: 0.8,
      # Can lead to difficulty in maintaining a broad perspective during conflicts
      conflict: 0.7
    },
    task_complexity: %{
      # Complex tasks enhance the engagement of this trait
      high: 1.3,
      # Moderate tasks maintain a steady trait influence
      medium: 1.1,
      # Simpler tasks may underutilize the capacity for big picture thinking
      low: 0.9
    },
    environmental_stability: %{
      # Baseline with consistent trait expression
      stable: 1.0,
      # Dynamic environments stimulate broader thinking
      dynamic: 1.2,
      # Chaotic settings might overwhelm and narrow focus
      chaotic: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :big_picture_thinking,
    # Reflects a strong baseline intensity for strategic and abstract thinking
    base_strength: 70,
    description: """
    Big picture thinking is characterized by an ability to synthesize information and recognize overarching patterns. Individuals with this trait excel at conceptualizing long-term strategies and identifying the broader implications of decisions.

    This trait influences behaviors such as visionary planning, strategic communication, and the ability to connect disparate ideas into a cohesive whole.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.Innovation,
      PrismaticTraits.Cognitive.AbstractReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.PragmaticDecisionMaking,
      PrismaticTraits.Cognitive.NarrowFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_vision,
      :conceptual_synthesis,
      :long_term_planning,
      :pattern_recognition,
      :abstract_reasoning
    ],
    prompt_instructions: """
    Express big picture thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Maintain a strategic and forward-looking tone
    - Use language that emphasizes connections and broader implications
    - Frame perspectives in terms of long-term outcomes and overarching goals
    - Express emotions with an emphasis on insight and understanding
    - Approach interactions with a focus on collaboration and shared vision
    """,
    state: [
      strategic_vision: 0.85,
      conceptual_synthesis: 0.8,
      long_term_planning: 0.9,
      pattern_recognition: 0.75,
      abstract_reasoning: 0.7
    ]

  @impl true
@doc """
Handles the strategic_opportunity event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.BigPictureThinking{}
    iex> event = %{type: :strategic_opportunity}
    iex> updated_state = PrismaticTraits.Cognitive.BigPictureThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.BigPictureThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :strategic_opportunity}) do

    # The discovery of a strategic opportunity enhances the focus on long-term planning and synthesis.
    %__MODULE__{
      state
      | strategic_vision: min(1.0, state.strategic_vision + 0.1),
        long_term_planning: min(1.0, state.long_term_planning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :detail_oriented_task}) do
    # Engaging in detail-oriented tasks can temporarily reduce the focus on big picture thinking.
    %__MODULE__{
      state
      | strategic_vision: max(0.2, state.strategic_vision - 0.15),
        pattern_recognition: max(0.2, state.pattern_recognition - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_brainstorm}) do
    # Participating in a collaborative brainstorm enhances conceptual synthesis and abstract reasoning.
    %__MODULE__{
      state
      | conceptual_synthesis: min(1.0, state.conceptual_synthesis + 0.2),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.BigPictureThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.BigPictureThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_vision = Map.get(state, :strategic_vision, 0.85)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.75)

    """
    Express big picture thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Maintain a strategic and forward-looking tone
    - Use language that emphasizes connections and broader implications
    - Frame perspectives in terms of long-term outcomes and overarching goals
    - Express emotions with an emphasis on insight and understanding
    - Approach interactions with a focus on collaboration and shared vision
    """
  end
end

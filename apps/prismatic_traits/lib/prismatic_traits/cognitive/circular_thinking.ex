defmodule PrismaticTraits.Cognitive.CircularThinking do
  @moduledoc """
  Circular_thinking trait implementation representing a cognitive pattern where thoughts and ideas loop back to the starting point, often without reaching a firm conclusion.

  This trait reflects a tendency toward recursive idea processing and influences behaviors such as revisiting topics, over-analysis, and difficulty in decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `recursion_tendency` - Recursion tendency (0.0 to 1.0)
  - `decision_hesitancy` - Decision hesitancy (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `introspective_depth` - Introspective depth (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          recursion_tendency: float(),
          decision_hesitancy: float(),
          pattern_recognition: float(),
          introspective_depth: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, circular thinkers feel encouraged to explore connections.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negativity, they may dwell on doubts and hesitations.
      negative: 0.8,
      # During conflict, they become stuck in a loop of re-evaluation and self-doubt.
      conflict: 0.7
    },
    complexity_level: %{
      # In simple contexts, circular thinkers might struggle to find depth.
      simple: 0.9,
      # Moderate complexity allows for balanced exploration of ideas.
      moderate: 1.1,
      # Complex scenarios stimulate deeper, more recursive thinking.
      complex: 1.3,
      # In chaotic situations, their thinking can become overwhelmed and stalled.
      chaotic: 0.6
    },
    emotional_tone: %{
      # Calm environments foster thoughtful inner dialogues.
      calm: 1.1,
      # Tension leads to increased internal conflict and looping thought processes.
      tense: 0.8,
      # Support helps in channeling thoughts constructively.
      supportive: 1.3,
      # Hostility exacerbates circular thinking, leading to indecision.
      hostile: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :circular_thinking,
    # Reflects a strong tendency toward recursive thought patterns
    base_strength: 70,
    description: """
    Circular thinking involves a cognitive loop where thoughts continually return to the starting point. 

    This trait influences behaviors by encouraging revisiting of ideas, fostering a deep exploration of concepts without necessarily arriving at conclusions, and affecting decision-making processes through over-analysis.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Cognitive.LinearThinking,
      PrismaticTraits.Behavioral.DirectAction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :creative_thinking,
      :introspection,
      :pattern_recognition
    ],
    prompt_instructions: """
    Express circular thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Use a thoughtful and reflective tone
    - Employ language that encourages exploration and questioning
    - Frame ideas as interconnected and cyclical rather than linear
    - Reflect emotions subtly, showing depth without definitive conclusions
    - Approach interactions with a willingness to revisit and re-evaluate
    """,
    state: [
      recursion_tendency: 0.75,
      decision_hesitancy: 0.85,
      pattern_recognition: 0.70,
      introspective_depth: 0.80
    ]

  @impl true
@doc """
Handles the deep_discussion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CircularThinking{}
    iex> event = %{type: :deep_discussion}
    iex> updated_state = PrismaticTraits.Cognitive.CircularThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CircularThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :deep_discussion}) do

    # In a deep discussion, circular thinkers find opportunities to explore ideas fully, enhancing recursion and introspection.
    %__MODULE__{
      state
      | recursion_tendency: min(1.0, state.recursion_tendency + 0.1),
        introspective_depth: min(1.0, state.introspective_depth + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # Urgent decisions challenge circular thinkers, often increasing hesitancy and reducing clarity.
    %__MODULE__{
      state
      | decision_hesitancy: min(1.0, state.decision_hesitancy + 0.2),
        pattern_recognition: max(0.2, state.pattern_recognition - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_brainstorm}) do
    # Creative brainstorming encourages circular thinkers to explore patterns and connections freely.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.15),
        recursion_tendency: min(1.0, state.recursion_tendency + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High-pressure scenarios can overwhelm circular thinkers, causing an increase in hesitancy and a decrease in introspection.
    %__MODULE__{
      state
      | decision_hesitancy: min(1.0, state.decision_hesitancy + 0.1),
        introspective_depth: max(0.2, state.introspective_depth - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CircularThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CircularThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    recursion_tendency = Map.get(state, :recursion_tendency, 0.75)
    decision_hesitancy = Map.get(state, :decision_hesitancy, 0.85)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.70)
    introspective_depth = Map.get(state, :introspective_depth, 0.80)

    """
    Embrace circular thinking by delving into the cyclical nature of ideas and interconnections.

    Specifically:
    - Adopt a reflective tone that invites contemplation
    - Use language that highlights the complexity and interlinking of ideas
    - Present thoughts as part of an ongoing dialogue rather than conclusive statements
    - Convey emotions with subtlety, focusing on inner exploration and understanding
    - Encourage revisiting ideas as a method of deepening understanding and uncovering patterns
    """
  end
end

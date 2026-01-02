defmodule PrismaticTraits.Cognitive.Idealism do
  @moduledoc """
  Idealism trait implementation representing a visionary and aspirational mindset.

  This trait reflects a tendency toward seeing possibilities and potential in situations and influences creative problem-solving and a focus on lofty goals.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `visionary_thinking` - Visionary thinking (0.0 to 1.0)
  - `aspirational_goals` - Aspirational goals (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `creative_strategy` - Creative strategy (0.0 to 1.0)
  - `future_orientation` - Future orientation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          visionary_thinking: float(),
          aspirational_goals: float(),
          abstract_thinking: float(),
          creative_strategy: float(),
          future_orientation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the idealist's vision, encouraging them to stay optimistic and ambitious.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly dampen idealism, causing a temporary retreat into introspection.
      negative: 0.8,
      # During conflict, idealism may falter as reality clashes with aspirations, leading to reduced visionary thinking.
      conflict: 0.7
    },
    environment: %{
      # A supportive environment enhances idealistic tendencies, fostering creativity and new ideas.
      supportive: 1.3,
      # Challenges may temper idealism, prompting more pragmatic thinking, though still within a visionary framework.
      challenging: 0.9,
      # Restrictive environments severely limit idealistic expression, pushing it into the background.
      restrictive: 0.6,
      # Innovative settings fuel idealistic visions, encouraging exploration of new possibilities.
      innovative: 1.4
    },
    emotional_state: %{
      # An optimistic emotional state amplifies idealistic thinking, leading to a focus on future possibilities.
      optimistic: 1.5,
      # Baseline
      neutral: 1.0,
      # Pessimism can significantly dampen idealism, shifting focus toward limitations and constraints.
      pessimistic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :idealism,
    base_strength: 70,
    description: """
    Idealism represents the propensity to envision and strive for perfection and possibilities beyond current realities. 
    It influences behaviors such as creative problem-solving, aspirational goal-setting, and a tendency to focus on what could be rather than what is.
    Idealism often manifests in communication styles that are forward-thinking and conceptually rich.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Visionary,
      PrismaticTraits.Cognitive.Innovative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Pragmatism,
      PrismaticTraits.Cognitive.Realism,
      PrismaticTraits.Cognitive.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_strategy,
      :long_term_vision,
      :abstract_thinking,
      :goal_setting,
      :future_orientation
    ],
    prompt_instructions: """
    Express idealism by focusing on abstract concepts and possibilities.

    Specifically:
    - Maintain a hopeful and forward-thinking tone
    - Use language that inspires and motivates
    - Frame situations in terms of potential growth and innovation
    - Emphasize positive emotional expression and aspirational goals
    - Approach interactions with an open mind and a willingness to explore
    """,
    state: [
      visionary_thinking: 0.8,
      aspirational_goals: 0.85,
      abstract_thinking: 0.75,
      creative_strategy: 0.7,
      future_orientation: 0.9
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Idealism{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.Idealism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Idealism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement enhances idealistic traits, boosting confidence in visionary thinking and aspirational goals.
    %__MODULE__{
      state
      | visionary_thinking: min(1.0, state.visionary_thinking + 0.1),
        aspirational_goals: min(1.0, state.aspirational_goals + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can temporarily dampen idealism, leading to a reduction in abstract thinking and creative strategies.
    %__MODULE__{
      state
      | abstract_thinking: max(0.5, state.abstract_thinking - 0.1),
        creative_strategy: max(0.5, state.creative_strategy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :innovative_environment}) do
    # An innovative environment stimulates idealism, enhancing future orientation and abstract thinking.
    %__MODULE__{
      state
      | future_orientation: min(1.0, state.future_orientation + 0.15),
        abstract_thinking: min(1.0, state.abstract_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # A restrictive environment suppresses idealistic traits, reducing the focus on visionary thinking and aspirational goals.
    %__MODULE__{
      state
      | visionary_thinking: max(0.4, state.visionary_thinking - 0.2),
        aspirational_goals: max(0.4, state.aspirational_goals - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Idealism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Idealism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    visionary_thinking = Map.get(state, :visionary_thinking, 0.8)
    aspirational_goals = Map.get(state, :aspirational_goals, 0.85)
    _abstract_thinking = Map.get(state, :abstract_thinking, 0.75)
    _creative_strategy = Map.get(state, :creative_strategy, 0.7)
    _future_orientation = Map.get(state, :future_orientation, 0.9)

    """
    Express idealism by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives to enhance visionary thinking at #{visionary_thinking * 100}%
    - Establish aspirational goals that inspire action at #{aspirational_goals * 100}%
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

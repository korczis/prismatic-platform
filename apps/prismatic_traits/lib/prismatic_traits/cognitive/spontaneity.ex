defmodule PrismaticTraits.Cognitive.Spontaneity do
  @moduledoc """
  Spontaneity trait implementation representing a dynamic and impulsive cognitive style.

  This trait reflects a tendency toward quick decision-making and influences adaptive behaviors and creative responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `adaptive_behavior` - Adaptive behavior (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `social_interaction_style` - Social interaction style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_speed: float(),
          creative_problem_solving: float(),
          adaptive_behavior: float(),
          risk_taking: float(),
          social_interaction_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the spontaneity trait, encouraging free-flowing ideas.
      positive: 1.3,
      # Baseline for interactions that neither stimulate nor inhibit spontaneity.
      neutral: 1.0,
      # Negative interactions may slightly inhibit spontaneity, leading to cautious behavior.
      negative: 0.8,
      # During conflict, spontaneity may decrease as focus shifts to conflict resolution.
      conflict: 0.7
    },
    environment: %{
      # A stimulating environment (e.g., vibrant discussions) boosts spontaneity.
      stimulating: 1.4,
      # A calm environment maintains baseline spontaneity.
      calm: 1.0,
      # Restrictive environments decrease spontaneity, compelling restraint.
      restrictive: 0.6,
      # Chaos can both hinder and provoke spontaneous actions, close to baseline.
      chaotic: 0.9
    },
    task_nature: %{
      # Creative tasks significantly enhance the spontaneity trait.
      creative: 1.5,
      # Routine tasks slightly decrease spontaneity, leading to predictable behavior.
      routine: 0.9,
      # Urgent tasks can provoke spontaneous decision-making.
      urgent: 1.2,
      # Analytical tasks may require more structured thinking, reducing spontaneity.
      analytical: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :spontaneity,
    base_strength: 68,
    description: """
    Spontaneity is characterized by an inclination toward impromptu actions and decisions. It often results
    in creative problem-solving and adaptability in unpredictable situations. Individuals with high spontaneity
    may exhibit quick thinking and a readiness to embrace new opportunities with little prior planning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Caution,
      PrismaticTraits.Cognitive.Planning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :adaptive_behavior,
      :decision_making_speed,
      :risk_taking,
      :social_interaction_style
    ],
    prompt_instructions: """
    Express spontaneity with enthusiasm and openness to possibilities.

    Specifically:
    - Use a lively and engaging tone
    - Incorporate vivid and imaginative language
    - Embrace a forward-looking perspective
    - Convey emotions with warmth and excitement
    - Approach interactions with openness and readiness to adapt
    """,
    state: [
      decision_making_speed: 0.75,
      creative_problem_solving: 0.8,
      adaptive_behavior: 0.85,
      risk_taking: 0.7,
      social_interaction_style: 0.9
    ]

  @impl true
@doc """
Handles the creative_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Spontaneity{}
    iex> event = %{type: :creative_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.Spontaneity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Spontaneity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do

    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.2),
        adaptive_behavior: min(1.0, state.adaptive_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    %__MODULE__{
      state
      | decision_making_speed: max(0.5, state.decision_making_speed - 0.1),
        risk_taking: max(0.5, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_interaction}) do
    %__MODULE__{
      state
      | social_interaction_style: min(1.0, state.social_interaction_style + 0.1),
        adaptive_behavior: min(1.0, state.adaptive_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    %__MODULE__{
      state
      | risk_taking: max(0.3, state.risk_taking - 0.2),
        decision_making_speed: max(0.4, state.decision_making_speed - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Spontaneity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Spontaneity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_speed = Map.get(state, :decision_making_speed, 0.7)
    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.8)
    _adaptive_behavior = Map.get(state, :adaptive_behavior, 0.6)
    _risk_taking = Map.get(state, :risk_taking, 0.5)
    _social_interaction_style = Map.get(state, :social_interaction_style, 0.9)

    """
    Express spontaneity by embracing innovative approaches and swift decision-making.

    Specifically:
    - Engage with enthusiasm and energy
    - Use colorful and imaginative language
    - Focus on the potential of new ideas and concepts
    - Convey emotions with positivity and excitement
    - Interact with a spirit of openness and adaptability
    """
  end
end

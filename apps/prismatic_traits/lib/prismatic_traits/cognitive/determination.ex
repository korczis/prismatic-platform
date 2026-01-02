defmodule PrismaticTraits.Cognitive.Determination do
  @moduledoc """
  Determination trait implementation representing an unwavering commitment to goals and resilience in the face of obstacles.

  This trait reflects a tendency toward persistence, grit, and a strong will, and influences behaviors such as goal-setting, perseverance, and overcoming setbacks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_focus` - Goal focus (0.0 to 1.0)
  - `perseverance` - Perseverance (0.0 to 1.0)
  - `resilience_level` - Resilience level (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_focus: float(),
          perseverance: float(),
          resilience_level: float(),
          stress_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster determination, reinforcing resolve and motivation.
      positive: 1.2,
      # Baseline - neutral interactions maintain the current level of determination.
      neutral: 1.0,
      # Negative interactions may slightly diminish determination, but resilience mitigates impact.
      negative: 0.8,
      # During conflict, determination might be challenged, requiring additional effort to maintain focus.
      conflict: 0.7
    },
    task_difficulty: %{
      # Easy tasks maintain determination without enhancing it.
      easy: 1.0,
      # Challenging tasks invigorate determination, encouraging effort and perseverance.
      challenging: 1.3,
      # Overwhelming tasks can strain determination, risking discouragement.
      overwhelming: 0.9,
      # Perceived impossible tasks severely test determination, often reducing resolve.
      impossible: 0.6
    },
    emotional_state: %{
      # Optimistic emotions significantly enhance determination by boosting morale.
      optimistic: 1.4,
      # A balanced emotional state sustains current levels of determination.
      balanced: 1.0,
      # Pessimism can undermine determination, leading to decreased motivation.
      pessimistic: 0.75,
      # Stress challenges determination, potentially reducing effectiveness.
      stressed: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :determination,
    # Reflects a strong baseline intensity for persistence and resolve.
    base_strength: 75,
    description: """
    Determination is characterized by a steadfast commitment to achieving goals, regardless of obstacles. 
    It influences behaviors such as setting ambitious goals, maintaining focus amidst challenges, and displaying resilience in the face of setbacks.
    Individuals with strong determination tend to exhibit unwavering commitment and a tenacious drive to succeed.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Procrastination,
      PrismaticTraits.Cognitive.Pessimism,
      PrismaticTraits.Cognitive.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :persistence,
      :resilience,
      :focus,
      :problem_solving
    ],
    prompt_instructions: """
    Express determination by exhibiting unwavering resolve and a proactive mindset.

    Specifically:
    - Maintain a confident and assertive tone
    - Use decisive and empowering language
    - Frame challenges as opportunities for growth
    - Convey a sense of urgency and importance
    - Approach interactions with a results-oriented mindset
    """,
    state: [
      goal_focus: 0.8,
      perseverance: 0.85,
      resilience_level: 0.75,
      stress_management: 0.7
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Determination{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.Determination.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Determination)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Successfully achieving a goal boosts determination, enhancing focus and perseverance.
    %__MODULE__{
      state
      | goal_focus: min(1.0, state.goal_focus + 0.1),
        perseverance: min(1.0, state.perseverance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback can challenge determination, slightly reducing focus and resilience.
    %__MODULE__{
      state
      | goal_focus: max(0.5, state.goal_focus - 0.1),
        resilience_level: max(0.5, state.resilience_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :motivation_boost}) do
    # An external motivation boost enhances determination, improving perseverance and stress management.
    %__MODULE__{
      state
      | perseverance: min(1.0, state.perseverance + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels challenge determination, reducing stress management and resilience.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.2),
        resilience_level: max(0.5, state.resilience_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Determination.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Determination.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_focus = Map.get(state, :goal_focus, 0.8)
    perseverance = Map.get(state, :perseverance, 0.85)
    resilience_level = Map.get(state, :resilience_level, 0.75)
    _stress_management = Map.get(state, :stress_management, 0.7)

    """
    Demonstrate determination by consistently pursuing goals and overcoming challenges with resilience.

    Specifically:
    - Maintain high levels of focus on objectives and tasks
    - Exhibit unwavering perseverance, even in difficult circumstances
    - Resilience should be evident in how setbacks are handled and overcome
    - Channel emotional energy towards achieving desired outcomes
    - Engage with tasks and interactions with a clear sense of purpose and commitment
    """
  end
end

defmodule PrismaticTraits.Cognitive.PositiveThinking do
  @moduledoc """
  Positive_thinking trait implementation representing an optimistic and constructive mindset.

  This trait reflects a tendency toward seeing the best in situations and influences resilience, motivation, and stress management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `resilience_under_pressure` - Resilience under pressure (0.0 to 1.0)
  - `motivation_maintenance` - Motivation maintenance (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `goal_oriented_behavior` - Goal oriented behavior (0.0 to 1.0)
  - `solution_focused_communication` - Solution focused communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          resilience_under_pressure: float(),
          motivation_maintenance: float(),
          stress_management: float(),
          goal_oriented_behavior: float(),
          solution_focused_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost optimism and reinforce positive thinking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly dampen optimism but don't overshadow it.
      negative: 0.8,
      # Conflict scenarios challenge this trait but can lead to growth through resolution.
      conflict: 0.7
    },
    environmental_stress: %{
      # In low-stress environments, positive thinking thrives and promotes well-being.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High stress tests resilience but can be a catalyst for positive adaptation.
      high: 0.6,
      # In crisis, the trait is challenged to maintain positivity but can lead to profound growth.
      crisis: 0.5
    },
    personal_goal_progress: %{
      # Achieving goals significantly enhances positive thinking and self-efficacy.
      achieved: 1.3,
      # Progressing well reinforces positivity and motivation.
      on_track: 1.1,
      # Lack of progress slightly tempers positivity but encourages reevaluation.
      stagnant: 0.9,
      # Regression challenges optimism but can inspire creative problem-solving.
      regressing: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :positive_thinking,
    # Represents a strong baseline intensity for maintaining optimism
    base_strength: 72,
    description: """
    Positive thinking represents a cognitive approach characterized by optimism and constructiveness.
    This trait influences behaviors such as resilience in adversity, motivation to achieve goals, and effective stress management.
    It encourages an open-minded perspective that focuses on solutions rather than problems.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Pessimism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :resilience_under_pressure,
      :motivation_maintenance,
      :stress_management,
      :goal_oriented_behavior,
      :solution_focused_communication
    ],
    prompt_instructions: """
    Express positive_thinking by maintaining an optimistic tone and focusing on constructive outcomes.

    Specifically:
    - Use encouraging and hopeful language
    - Choose words that highlight potential and opportunity
    - Frame challenges as opportunities for growth
    - Express emotions with warmth and positivity
    - Approach interactions with an open and supportive attitude
    """,
    state: [
      resilience_under_pressure: 0.85,
      motivation_maintenance: 0.8,
      stress_management: 0.75,
      goal_oriented_behavior: 0.9,
      solution_focused_communication: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PositiveThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.PositiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PositiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces optimism, enhancing resilience and motivation.
    %__MODULE__{
      state
      | resilience_under_pressure: min(1.0, state.resilience_under_pressure + 0.1),
        motivation_maintenance: min(1.0, state.motivation_maintenance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback challenges optimism, requiring effort to maintain motivation.
    %__MODULE__{
      state
      | resilience_under_pressure: max(0.2, state.resilience_under_pressure - 0.15),
        motivation_maintenance: max(0.2, state.motivation_maintenance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving a goal boosts confidence and further motivates goal-oriented behavior.
    %__MODULE__{
      state
      | goal_oriented_behavior: min(1.0, state.goal_oriented_behavior + 0.2),
        solution_focused_communication: min(1.0, state.solution_focused_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test stress management and resilience, though they can also lead to growth.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.1),
        resilience_under_pressure: max(0.2, state.resilience_under_pressure - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PositiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PositiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    resilience_under_pressure = Map.get(state, :resilience_under_pressure, 0.7)
    motivation_maintenance = Map.get(state, :motivation_maintenance, 0.7)

    """
    Express positive_thinking by focusing on constructive outcomes and maintaining a hopeful perspective.

    Specifically:
    - Emphasize resilience by showing confidence in overcoming challenges
    - Maintain motivation by highlighting progress and potential
    - Use language that conveys optimism and possibility
    - Frame difficulties as opportunities for new solutions
    - Engage with others in a supportive and encouraging manner
    """
  end
end

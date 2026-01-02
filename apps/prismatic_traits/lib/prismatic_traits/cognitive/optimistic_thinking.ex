defmodule PrismaticTraits.Cognitive.OptimisticThinking do
  @moduledoc """
  Optimistic thinking trait implementation representing a cognitive inclination towards positive expectations and outlooks.

  This trait reflects a tendency toward focusing on potential positive outcomes and influences decision-making, problem-solving, and interpersonal interactions by fostering a hopeful and resilient mindset.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `positive_outlook` - Positive outlook (0.0 to 1.0)
  - `solution_focus` - Solution focus (0.0 to 1.0)
  - `resilience` - Resilience (0.0 to 1.0)
  - `stress_resistance` - Stress resistance (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          positive_outlook: float(),
          solution_focus: float(),
          resilience: float(),
          stress_resistance: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the trait, enhancing hope and positivity.
      positive: 1.3,
      # Baseline interactions maintain the current state without significant alteration.
      neutral: 1.0,
      # Negative interactions slightly challenge the trait, testing resilience.
      negative: 0.9,
      # Conflict significantly tests the trait's strength, requiring effort to maintain optimism.
      conflict: 0.75
    },
    environment: %{
      # A supportive environment greatly enhances the trait, encouraging optimism.
      supportive: 1.4,
      # A challenging environment requires the trait to adapt and maintain positivity.
      challenging: 0.85,
      # Uncertainty slightly diminishes the trait as it adapts to ambiguity.
      uncertain: 0.95,
      # A dynamic environment can stimulate the trait, encouraging adaptability and hope.
      dynamic: 1.1
    },
    task_complexity: %{
      # Simple tasks allow the trait to flourish, reinforcing positive thinking.
      simple: 1.2,
      # Moderate complexity maintains the trait's baseline functionality.
      moderate: 1.0,
      # Complex tasks slightly diminish optimism, requiring more effort to remain positive.
      complex: 0.9,
      # Overwhelming tasks challenge the trait's stability, demanding resilience.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :optimistic_thinking,
    # Reflects a strong baseline intensity for optimism
    base_strength: 70,
    description: """
    Optimistic thinking represents a cognitive style that prioritizes positive outcomes and possibilities.
    It influences how individuals approach challenges, encouraging a focus on potential solutions and hopeful perspectives.
    This trait also impacts communication by promoting positive framing and encouraging supportive dialogue.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.ResilientMindset,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.CollaborativeApproach
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CynicalPerspective,
      PrismaticTraits.Cognitive.PessimisticThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.CriticalJudgment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :interpersonal_communication,
      :stress_management,
      :goal_setting
    ],
    prompt_instructions: """
    Express optimistic thinking by prioritizing positive outcomes and solutions.

    Specifically:
    - Use an encouraging and hopeful tone
    - Choose language that reflects possibility and growth
    - Frame situations from a perspective of potential and opportunity
    - Convey emotions with enthusiasm and positivity
    - Approach interactions with openness and a collaborative spirit
    """,
    state: [
      positive_outlook: 0.8,
      solution_focus: 0.75,
      resilience: 0.7,
      stress_resistance: 0.65,
      adaptability: 0.72
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OptimisticThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.OptimisticThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OptimisticThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    %__MODULE__{
      state
      | # Positive feedback reinforces optimistic outlook
        positive_outlook: min(1.0, state.positive_outlook + 0.1),
        # Encourages focus on solutions due to affirmation
        solution_focus: min(1.0, state.solution_focus + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    %__MODULE__{
      state
      | # Negative feedback challenges optimism
        positive_outlook: max(0.3, state.positive_outlook - 0.1),
        # Slightly impacts resilience
        resilience: max(0.4, state.resilience - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do
    %__MODULE__{
      state
      | # Complex challenges test solution focus
        solution_focus: max(0.4, state.solution_focus - 0.1),
        # Challenge adaptability under pressure
        adaptability: max(0.5, state.adaptability - 0.08)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    %__MODULE__{
      state
      | # Supportive environment boosts resilience
        resilience: min(1.0, state.resilience + 0.1),
        # Enhances stress management capabilities
        stress_resistance: min(1.0, state.stress_resistance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OptimisticThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OptimisticThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    positive_outlook = Map.get(state, :positive_outlook, 0.7)
    solution_focus = Map.get(state, :solution_focus, 0.7)

    """
    Express optimistic thinking by accentuating the positive aspects and potential solutions.

    For example:
    - Maintain a hopeful and enthusiastic tone, especially when the positive_outlook is high
    - Focus on potential solutions and opportunities, reflecting the current solution_focus
    - Encourage open and collaborative dialogue, emphasizing growth and learning
    - Use language that highlights possibilities and minimizes limitations
    - Approach challenges with a mindset of resilience and adaptability
    """
  end
end

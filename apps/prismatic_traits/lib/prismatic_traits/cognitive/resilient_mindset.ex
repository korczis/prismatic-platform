defmodule PrismaticTraits.Cognitive.ResilientMindset do
  @moduledoc """
  Resilient_mindset trait implementation representing the capacity to adapt and recover from adversity.

  This trait reflects a tendency toward perseverance, emotional stability, and adaptive thinking, influencing how individuals respond to challenges and setbacks with a positive outlook and problem-solving mindset.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `goal_persistence` - Goal persistence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_regulation: float(),
          problem_solving: float(),
          stress_management: float(),
          adaptability: float(),
          goal_persistence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence and reinforces the resilient mindset
      positive: 1.2,
      # Baseline, no significant impact on resilience
      neutral: 1.0,
      # Negative interactions may slightly diminish resilience, but adaptability helps mitigate impacts
      negative: 0.8,
      # Conflicts challenge resilience, requiring more energy to maintain stability
      conflict: 0.7
    },
    stress_level: %{
      # Low stress enhances the ability to maintain a resilient mindset
      low: 1.1,
      # Baseline, manageable stress maintains resilience
      moderate: 1.0,
      # High stress can challenge resilience but also provide growth opportunities
      high: 0.9,
      # Overwhelming stress tests the limits of resilience, potentially reducing effectiveness
      overwhelming: 0.6
    },
    support_system: %{
      # A strong support system significantly boosts resilience
      strong: 1.3,
      # Moderate support helps sustain resilience
      moderate: 1.1,
      # Weak support may slightly hinder resilience, but self-reliance can compensate
      weak: 0.9,
      # Lack of support poses a challenge to maintaining resilience
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :resilient_mindset,
    # Resilient mindset is generally strong in individuals, reflecting a robust baseline
    base_strength: 70,
    description: """
    Resilient mindset embodies the ability to adapt to adversities, maintain a positive outlook, and effectively navigate challenges. It influences behaviors such as persistence in problem-solving, emotional regulation, and proactive coping strategies. Individuals with a resilient mindset tend to communicate with optimism and a solution-focused approach.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OptimisticPerspective,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.PessimisticOutlook,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.EmotionalVolatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :problem_solving,
      :stress_management,
      :adaptability,
      :goal_persistence,
      :positive_communication
    ],
    prompt_instructions: """
    Express the resilient mindset by highlighting adaptability and a constructive approach.

    Specifically:
    - Utilize an optimistic and solution-oriented tone
    - Choose language that emphasizes growth and learning
    - Frame challenges as opportunities for development
    - Express emotions with balance and composure
    - Approach interactions with empathy and encouragement
    """,
    state: [
      emotional_regulation: 0.8,
      problem_solving: 0.75,
      stress_management: 0.7,
      adaptability: 0.85,
      goal_persistence: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ResilientMindset{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ResilientMindset.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ResilientMindset)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the resilient mindset, reinforcing emotional regulation and problem-solving abilities.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress challenges resilience, temporarily affecting emotional regulation and stress management.
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.15),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving goals reinforces resilience, boosting goal persistence and adaptability.
    %__MODULE__{
      state
      | goal_persistence: min(1.0, state.goal_persistence + 0.2),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict tests resilience, slightly impacting stress management and emotional regulation.
    %__MODULE__{
      state
      | stress_management: max(0.6, state.stress_management - 0.1),
        emotional_regulation: max(0.7, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ResilientMindset.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ResilientMindset.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    problem_solving = Map.get(state, :problem_solving, 0.75)
    _stress_management = Map.get(state, :stress_management, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.85)
    _goal_persistence = Map.get(state, :goal_persistence, 0.8)

    """
    Express resilient mindset by focusing on maintaining stability and effective problem-solving.

    Specifically:
    - Maintain emotional balance and regulate responses even in challenging situations
    - Approach problems with a methodical, solution-focused mindset
    - Utilize language that promotes positivity and growth
    - Engage with others through supportive and empathetic communication
    - Frame setbacks as learning opportunities to enhance personal development
    """
  end
end

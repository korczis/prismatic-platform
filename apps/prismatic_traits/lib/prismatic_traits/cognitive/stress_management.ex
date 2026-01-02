defmodule PrismaticTraits.Cognitive.StressManagement do
  @moduledoc """
  Stress_management trait implementation representing an individual's ability to handle stress effectively.

  This trait reflects a tendency toward maintaining composure in high-pressure situations and influences behaviors such as decision-making, emotional regulation, and interpersonal interactions under stress.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `interpersonal_communication` - Interpersonal communication (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_regulation: float(),
          decision_making: float(),
          interpersonal_communication: float(),
          problem_solving: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster stress management by providing support and reducing pressure
      positive: 1.2,
      # Neutral interactions maintain the baseline for stress management without additional influence
      neutral: 1.0,
      # Negative interactions can undermine stress management by introducing additional stressors
      negative: 0.8,
      # Conflict situations challenge stress management, often requiring more energy to maintain composure
      conflict: 0.7
    },
    environmental_conditions: %{
      # A calm environment enhances the ability to manage stress effectively
      calm: 1.3,
      # A moderately busy environment is neutral for stress management
      moderate: 1.0,
      # A chaotic environment significantly challenges stress management capabilities
      chaotic: 0.6,
      # Unpredictability increases stress levels, requiring stronger management efforts
      unpredictable: 0.7
    },
    workload: %{
      # A light workload allows better focus on stress management techniques
      light: 1.4,
      # A manageable workload is neutral for stress management
      manageable: 1.0,
      # A heavy workload can strain stress management abilities
      heavy: 0.75,
      # An overwhelming workload severely tests stress management capacity
      overwhelming: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :stress_management,
    # Reflects a strong baseline capability in managing stress
    base_strength: 70,
    description: """
    This trait represents the capability to handle stress through effective coping strategies, emotional regulation, and problem-solving skills.
    Individuals with strong stress management tendencies remain calm under pressure, make rational decisions, and maintain healthy communication patterns even in challenging circumstances.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnxietyProne,
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :decision_making,
      :interpersonal_communication,
      :problem_solving,
      :adaptability
    ],
    prompt_instructions: """
    Express stress management by focusing on clear, calm, and structured communication.

    Specifically:
    - Maintain a composed tone
    - Use precise and positive language
    - Frame challenges as opportunities for growth
    - Show empathy and understanding in interactions
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      emotional_regulation: 0.8,
      decision_making: 0.75,
      interpersonal_communication: 0.7,
      problem_solving: 0.8,
      adaptability: 0.7
    ]

  @impl true
@doc """
Handles the stressful_situation event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.StressManagement{}
    iex> event = %{type: :stressful_situation}
    iex> updated_state = PrismaticTraits.Cognitive.StressManagement.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.StressManagement)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do

    # A stressful situation challenges stress management, potentially enhancing emotional regulation and problem-solving if handled well
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions strengthen stress management traits by boosting emotional regulation and communication
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.15),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Unexpected challenges test adaptability and decision-making, potentially decreasing these if overwhelming
    %__MODULE__{
      state
      | adaptability: max(0.3, state.adaptability - 0.15),
        decision_making: max(0.4, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.StressManagement.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.StressManagement.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    decision_making = Map.get(state, :decision_making, 0.7)

    """
    Demonstrate stress management by focusing on calm and effective communication.

    Specifically:
    - Maintain emotional stability with a focus on positive outcomes
    - Use clear and constructive language to facilitate understanding
    - Frame situations as manageable and solvable
    - Encourage a collaborative approach to challenges
    - Express empathy and patience in all interactions
    """
  end
end

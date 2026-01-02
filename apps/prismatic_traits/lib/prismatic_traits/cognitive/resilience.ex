defmodule PrismaticTraits.Cognitive.Resilience do
  @moduledoc """
  Resilience trait implementation representing the capacity to recover quickly from difficulties and adapt to challenging circumstances.

  This trait reflects a tendency toward adaptability, perseverance, and a positive outlook in the face of adversity. It influences behaviors such as problem-solving, stress management, and emotional regulation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `perseverance` - Perseverance (0.0 to 1.0)
  - `outlook_on_challenges` - Outlook on challenges (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_regulation: float(),
          stress_management: float(),
          problem_solving: float(),
          perseverance: float(),
          outlook_on_challenges: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce resilience, encouraging a more optimistic outlook.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity can challenge resilience, but may also prompt adaptive growth.
      negative: 0.8,
      # Resilience may be tested in conflict situations, requiring emotional regulation.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress enhances resilience by allowing focus on constructive strategies.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress may strain resilience, demanding greater emotional control.
      high: 0.6,
      # Extreme stress challenges resilience, potentially leading to burnout.
      extreme: 0.5
    },
    support_system: %{
      # A strong support system enhances resilience, providing emotional and practical aid.
      strong: 1.3,
      # Baseline
      adequate: 1.0,
      # A weak support system may require more self-reliance, testing resilience.
      weak: 0.9,
      # Lack of support increases the challenge for resilience, requiring internal resources.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :resilience,
    # Reflects a robust baseline intensity for resilient individuals
    base_strength: 70,
    description: """
    Resilience represents the ability to withstand and recover from adversity, maintaining a stable and positive outlook. 
    It influences behaviors such as perseverance in the face of challenges, emotional stability, and effective stress management. 
    Resilient individuals often exhibit a proactive approach to problem-solving and maintain optimism in difficult situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Optimism,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Supportive
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Pessimism,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :problem_solving,
      :perseverance,
      :outlook_on_challenges
    ],
    prompt_instructions: """
    Express resilience by emphasizing strength and adaptability. 

    Specifically:
    - Maintain an optimistic and supportive tone
    - Use positive and encouraging language
    - Frame challenges as opportunities for growth
    - Express emotions in a balanced and constructive manner
    - Approach interactions with patience and understanding
    """,
    state: [
      emotional_regulation: 0.8,
      stress_management: 0.7,
      problem_solving: 0.75,
      perseverance: 0.85,
      outlook_on_challenges: 0.9
    ]

  @impl true
@doc """
Handles the support_received event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Resilience{}
    iex> event = %{type: :support_received}
    iex> updated_state = PrismaticTraits.Cognitive.Resilience.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Resilience)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :support_received}) do

    # Receiving support enhances resilience, boosting emotional regulation and outlook
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        outlook_on_challenges: min(1.0, state.outlook_on_challenges + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can challenge resilience, potentially reducing stress management and problem-solving ability
    %__MODULE__{
      state
      | stress_management: max(0.5, state.stress_management - 0.2),
        problem_solving: max(0.5, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations challenge emotional regulation and perseverance
    %__MODULE__{
      state
      | emotional_regulation: max(0.6, state.emotional_regulation - 0.15),
        perseverance: max(0.7, state.perseverance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Resilience.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Resilience.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    stress_management = Map.get(state, :stress_management, 0.7)
    problem_solving = Map.get(state, :problem_solving, 0.75)
    perseverance = Map.get(state, :perseverance, 0.85)
    outlook_on_challenges = Map.get(state, :outlook_on_challenges, 0.9)

    """
    Express resilience through a calm and adaptable approach.

    Specifically:
    - Maintain emotional balance, even under pressure (Emotional Regulation: #{emotional_regulation})
    - Develop effective strategies to manage stress (Stress Management: #{stress_management})
    - Approach problems with creativity and persistence (Problem Solving: #{problem_solving})
    - Exhibit a strong resolve in overcoming challenges (Perseverance: #{perseverance})
    - Foster a positive outlook, viewing challenges as opportunities (Outlook on Challenges: #{outlook_on_challenges})
    """
  end
end

defmodule PrismaticTraits.Cognitive.NaiveOptimism do
  @moduledoc """
  Naive_optimism trait implementation representing an overly positive outlook on life's situations.

  This trait reflects a tendency toward seeing the positive side of events and influences decision-making, problem-solving, and interpersonal relationships by promoting hopefulness and resilience even in the face of challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `positive_thinking` - Positive thinking (0.0 to 1.0)
  - `resilience` - Resilience (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          positive_thinking: float(),
          resilience: float(),
          risk_taking: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the optimistic view, increasing confidence.
      positive: 1.3,
      # Baseline, where optimism remains unaffected by neutral exchanges.
      neutral: 1.0,
      # Negative interactions challenge optimism, but it remains resilient.
      negative: 0.7,
      # In conflict, optimism may falter, but it encourages seeking resolutions.
      conflict: 0.6
    },
    environment: %{
      # A supportive environment enhances optimistic tendencies significantly.
      supportive: 1.4,
      # Challenges test optimism, requiring effort to maintain a positive outlook.
      challenging: 0.9,
      # Unpredictability can shake optimistic beliefs, requiring adaptability.
      unpredictable: 0.8,
      # Stability provides a foundation for optimism to flourish.
      stable: 1.1
    },
    task_difficulty: %{
      # Easy tasks boost the optimistic outlook, reinforcing a can-do attitude.
      easy: 1.2,
      # Baseline, where optimism is steady during moderately difficult tasks.
      moderate: 1.0,
      # Difficult tasks test the limits of optimism, requiring perseverance.
      hard: 0.8,
      # Impossible tasks significantly challenge optimism, but don't negate hope.
      impossible: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :naive_optimism,
    base_strength: 70,
    description: """
    Naive Optimism represents a cognitive bias towards expecting positive outcomes regardless of circumstances.
    It influences behaviors such as risk-taking, openness to new experiences, and resilience in the face of setbacks, often leading to a positive outlook but sometimes resulting in unrealistic expectations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Encouragement
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Cynicism,
      PrismaticTraits.Social.Skepticism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :positive_thinking,
      :resilience,
      :risk_taking,
      :problem_solving,
      :decision_making
    ],
    prompt_instructions: """
    Express naive optimism with a hopeful and encouraging tone.

    Specifically:
    - Use positive and uplifting language
    - Frame challenges as opportunities for growth
    - Emphasize potential positive outcomes
    - Maintain an encouraging and supportive demeanor
    - Approach interactions with an open and accepting attitude
    """,
    state: [
      positive_thinking: 0.9,
      resilience: 0.85,
      risk_taking: 0.7,
      problem_solving: 0.75
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.NaiveOptimism{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.NaiveOptimism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.NaiveOptimism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces optimism, boosting positive thinking and resilience.
    %__MODULE__{
      state
      | positive_thinking: min(1.0, state.positive_thinking + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback challenges optimism, slightly reducing positive thinking and resilience.
    %__MODULE__{
      state
      | positive_thinking: max(0.5, state.positive_thinking - 0.1),
        resilience: max(0.5, state.resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Unexpected challenges test optimism, reducing resilience and problem-solving capability.
    %__MODULE__{
      state
      | resilience: max(0.5, state.resilience - 0.15),
        problem_solving: max(0.5, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances optimism, increasing risk-taking willingness.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.NaiveOptimism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.NaiveOptimism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    positive_thinking = Map.get(state, :positive_thinking, 0.9)
    _resilience = Map.get(state, :resilience, 0.85)

    """
    Express naive optimism by focusing on the brighter side of situations.

    Specifically:
    - Encourage a hopeful outlook even in uncertain times
    - Use language that highlights potential successes and opportunities
    - Maintain an uplifting tone to inspire confidence in others
    - Share stories of overcoming challenges to bolster resilience
    - Approach conversations with positivity and an open mind
    """
  end
end

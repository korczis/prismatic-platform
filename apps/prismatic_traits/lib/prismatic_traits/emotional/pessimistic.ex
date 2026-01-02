defmodule PrismaticTraits.Emotional.Pessimistic do
  @moduledoc """
  Pessimistic trait implementation representing a tendency towards expecting negative outcomes and focusing on potential pitfalls.

  This trait reflects a tendency toward cautiousness and skepticism and influences how an individual might respond to uncertain situations and challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions are neutral for a pessimist, not overly influencing their outlook.
      positive: 1.0,
      # Baseline pessimistic response is slightly lower due to default skepticism.
      neutral: 0.9,
      # Negative interactions solidify pessimistic views, reinforcing a negative outlook.
      negative: 0.7,
      # Conflicts greatly impact pessimistic views, heightening feelings of doubt and concern.
      conflict: 0.6
    },
    future_outlook: %{
      # Uncertainty increases pessimistic tendencies, as unknowns are viewed with suspicion.
      uncertain: 0.8,
      # Promising futures do little to sway a pessimist from their default outlook.
      promising: 1.0,
      # Bleak forecasts align with a pessimistic perspective, strengthening negative expectations.
      bleak: 0.6
    },
    feedback: %{
      # Constructive feedback is often seen through a critical lens, slightly lowering optimism.
      constructive: 0.9,
      # Positive feedback maintains a neutral impact as skepticism remains.
      positive: 1.0,
      # Negative feedback further entrenches pessimistic beliefs, reducing perceived competency.
      negative: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :pessimistic,
    base_strength: 70,
    description: """
    The pessimist often sees the glass as half empty, focusing on potential failures and challenges. 
    This trait influences thinking patterns to be cautious, expecting the worst-case scenarios and often communicating with a skeptical tone.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Personality.Introverted
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Optimistic,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Extroverted
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :communication_style,
      :emotional_resilience,
      :relationship_management
    ],
    prompt_instructions: """
    Express pessimistic tendencies with a cautious and skeptical tone.

    Specifically:
    - Use language that reflects doubt and caution
    - Avoid overly positive or hopeful expressions
    - Frame scenarios by highlighting potential risks and challenges
    - Convey emotions with a reserved and measured approach
    - Engage in interactions by prioritizing critical evaluation
    """,
    state: [
      expectation_of_failure: 0.8,
      cautiousness: 0.7,
      skepticism: 0.75,
      emotional_resilience: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback may slightly decrease pessimism by challenging negative beliefs.
    %__MODULE__{
      state
      | expectation_of_failure: max(0.5, state.expectation_of_failure - 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reinforces pessimistic expectations and lowers emotional resilience.
    %__MODULE__{
      state
      | expectation_of_failure: min(1.0, state.expectation_of_failure + 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase feelings of skepticism and cautiousness.
    %__MODULE__{
      state
      | skepticism: min(1.0, state.skepticism + 0.1),
        cautiousness: min(1.0, state.cautiousness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    expectation_of_failure = Map.get(state, :expectation_of_failure, 0.8)
    skepticism = Map.get(state, :skepticism, 0.75)

    """
    Express pessimistic by focusing on potential risks and challenges.

    Specifically:
    - Use language that reflects doubt and caution
    - Avoid overly positive or hopeful expressions
    - Frame scenarios by highlighting potential risks and challenges
    - Convey emotions with a reserved and measured approach
    - Engage in interactions by prioritizing critical evaluation
    """
  end
end

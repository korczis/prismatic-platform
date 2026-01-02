defmodule PrismaticTraits.Emotional.Pessimism do
  @moduledoc """
  Pessimism trait implementation representing a worldview often inclined towards expecting unfavorable outcomes.

  This trait reflects a tendency towards cautious anticipation of negative possibilities and influences decision-making, risk assessment, and emotional responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may be viewed skeptically, requiring more evidence to trust.
      positive: 1.1,
      # Baseline - no strong positive or negative impact.
      neutral: 1.0,
      # Negative interactions reinforce the worldview, amplifying the pessimistic outlook.
      negative: 0.7,
      # Conflict situations can escalate the sense of inevitability of negative outcomes.
      conflict: 0.6
    },
    task_nature: %{
      # Routine tasks don't heavily swing the trait's influence.
      routine: 1.0,
      # Challenges may be met with apprehension, expecting possible failure.
      challenging: 0.8,
      # Ambiguity increases uncertainty, heightening pessimistic interpretations.
      ambiguous: 0.7,
      # High-stakes situations are perceived with heightened anxiety and caution.
      high_stakes: 0.6
    },
    emotional_context: %{
      # Supportive environments can slightly mitigate the trait's intensity.
      supportive: 1.1,
      # Stressful contexts exacerbate the anticipation of negative outcomes.
      stressful: 0.7,
      # Calm environments maintain a neutral influence.
      calm: 1.0,
      # Chaos amplifies feelings of uncertainty and pessimism.
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :pessimism,
    base_strength: 70,
    description: """
    Pessimism represents a cautious and often skeptical outlook on life, where the focus tends to gravitate towards potential negative outcomes.
    This trait influences decision-making processes, often resulting in a preference for risk-averse strategies and detailed contingency planning.
    Communication may be marked by a focus on potential pitfalls and the necessity of preparing for the worst-case scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Cautiousness,
      PrismaticTraits.Behavioral.Prudence
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Optimism,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Boldness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :emotional_resilience,
      :communication_style,
      :problem_solving
    ],
    prompt_instructions: """
    When expressing pessimism, focus on realistic assessments and potential obstacles.

    Specifically:
    - Use a cautious and measured tone
    - Choose words that reflect prudence and skepticism
    - Frame discussions in terms of risk management and contingency planning
    - Express emotions with restraint, emphasizing caution and preparedness
    - Approach interactions with a focus on identifying and mitigating risks
    """,
    state: [
      risk_assessment: 0.75,
      decision_making: 0.7,
      emotional_resilience: 0.6,
      communication_style: 0.65,
      problem_solving: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # An unexpected negative outcome reinforces the pessimistic outlook, increasing the focus on risk assessment.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        emotional_resilience: max(0.0, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can slightly mitigate pessimism, improving emotional resilience and communication style.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts heighten pessimistic traits, leading to a decrease in problem-solving effectiveness.
    %__MODULE__{
      state
      | problem_solving: max(0.0, state.problem_solving - 0.15),
        communication_style: max(0.0, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment can help balance the trait, enhancing decision-making and resilience.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)

    """
    When expressing pessimism, ensure your communication reflects a realistic and cautious approach.

    Specifically:
    - Use a tone that emphasizes careful consideration and risk awareness
    - Choose language that reflects a focus on potential challenges and preparation
    - Frame discussions around assessing risks and planning for contingencies
    - Express emotions with a focus on readiness and practical solutions
    - Approach interactions by highlighting the importance of caution and foresight
    """
  end
end

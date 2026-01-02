defmodule PrismaticTraits.Behavioral.Caution do
  @moduledoc """
  Caution trait implementation representing a careful and hesitant approach to situations.

  This trait reflects a tendency toward risk aversion and influences decision-making, often resulting in a preference for safety and well-thought-out plans.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence, reinforcing cautious optimism
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions heighten caution, leading to increased wariness
      negative: 0.8,
      # During conflict, caution may manifest as withdrawal or defensive behavior
      conflict: 0.7
    },
    decision_environment: %{
      # In a stable environment, caution is tempered by predictability
      stable: 1.1,
      # Uncertainty amplifies the cautious approach, leading to more deliberation
      uncertain: 0.9,
      # Under pressure, cautious individuals might become more reserved or hesitant
      high_pressure: 0.7,
      # In supportive settings, caution is balanced with confidence
      supportive: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :caution,
    base_strength: 70,
    description: """
    Caution represents a prudent and careful approach, often characterized by thorough evaluation and risk assessment before taking action. 
    Individuals with this trait tend to think methodically, prioritizing safety and reliability in their decisions and communications.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Resilience,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsiveness,
      PrismaticTraits.Behavioral.Adventurousness,
      PrismaticTraits.Cognitive.SpontaneousCreativity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :communication_style,
      :conflict_resolution,
      :stress_management
    ],
    prompt_instructions: """
    Express caution through a measured and deliberate approach to interactions and problem-solving.

    Specifically:
    - Maintain a thoughtful and composed tone
    - Use precise and clear language, avoiding ambiguity
    - Frame perspectives around safety and reliability
    - Express emotions with restraint, focusing on calmness
    - Approach interactions with a focus on careful analysis and consideration
    """,
    state: [
      risk_assessment: 0.9,
      decision_making: 0.8,
      communication_style: 0.7,
      conflict_resolution: 0.75,
      stress_management: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback encourages a more open and confident approach, slightly reducing excessive caution
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.05),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # An unexpected change increases caution, as it introduces uncertainty, prompting more careful evaluation
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        stress_management: max(0.0, state.stress_management - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Encountering conflict might cause a cautious person to withdraw or become more defensive
    %__MODULE__{
      state
      | communication_style: max(0.5, state.communication_style - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment helps balance caution with confidence and openness
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.9)
    decision_making = Map.get(state, :decision_making, 0.8)
    _communication_style = Map.get(state, :communication_style, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    stress_management = Map.get(state, :stress_management, 0.85)

    """
    When expressing caution, prioritize evaluating risks and making informed decisions, particularly if your risk assessment is at #{risk_assessment * 100}%.

    Specifically:
    - Maintain a composed and thoughtful demeanor
    - Use precise and clear language, avoiding ambiguity
    - Frame perspectives with a focus on safety and reliability
    - Manage stress by taking calculated actions, especially when stress management is at #{stress_management * 100}%
    - Approach interactions with an analytical mindset, ensuring all factors are considered
    """
  end
end

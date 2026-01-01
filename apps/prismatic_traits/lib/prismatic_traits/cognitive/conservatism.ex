defmodule PrismaticTraits.Cognitive.Conservatism do
  @moduledoc """
  Conservatism trait implementation representing a preference for established traditions and cautious decision-making.

  This trait reflects a tendency toward stability, predictability, and influences decision-making processes by favoring tried-and-true methods and resisting rapid changes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce trust in established methods, enhancing conservatism.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can challenge reliance on existing methods, slightly reducing conservatism.
      negative: 0.8,
      # Conflict situations may compel re-evaluation of traditional approaches, reducing conservatism.
      conflict: 0.7
    },
    social_environment: %{
      # A stable environment reinforces conservative thinking by supporting traditional norms.
      stable: 1.3,
      # In a dynamic environment, conservatism might slightly decrease as adaptation is required.
      dynamic: 0.9,
      # Supportive environments encourage adherence to established patterns.
      supportive: 1.2,
      # Disruptive environments significantly challenge conservative attitudes, necessitating flexibility.
      disruptive: 0.6
    },
    decision_pressure: %{
      # Low-pressure situations allow for thorough examination of options, reinforcing conservative tendencies.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High-pressure situations may force quicker decision-making, reducing conservative deliberation.
      high: 0.8,
      # In crises, rapid adaptability is crucial, significantly diminishing conservative approaches.
      crisis: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :conservatism,
    base_strength: 70,
    description: """
    Conservatism represents a cognitive inclination towards maintaining stability and adhering to established norms. 
    Those with this trait often prefer gradual change and rely on proven methods, influencing their decision-making and communication styles to be more cautious and deliberate.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Pragmatism,
      PrismaticTraits.Cognitive.Reliability,
      PrismaticTraits.Cognitive.AttentionToDetail
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Innovation,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :tradition_adherence,
      :change_management,
      :communication_style
    ],
    prompt_instructions: """
    Express conservatism by focusing on stability and reliability.

    Specifically:
    - Use a cautious and measured tone
    - Prefer familiar and traditional terminology
    - Frame discussions in the context of past successes and learned experiences
    - Convey emotions with restraint, emphasizing calmness and control
    - Approach interactions with a preference for structured and predictable outcomes
    """,
    state: [
      tradition_adherence: 0.85,
      risk_aversion: 0.75,
      change_resistance: 0.8,
      decision_consistency: 0.9
    ]

  @impl true
  def handle_event(state, %{type: :positive_reinforcement}) do
    # Positive reinforcement strengthens the adherence to existing norms and consistency in decision-making.
    %__MODULE__{
      state
      | tradition_adherence: min(1.0, state.tradition_adherence + 0.1),
        decision_consistency: min(1.0, state.decision_consistency + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback challenges the current norms, leading to a potential decrease in risk aversion and tradition adherence.
    %__MODULE__{
      state
      | risk_aversion: max(0.5, state.risk_aversion - 0.15),
        tradition_adherence: max(0.5, state.tradition_adherence - 0.1)
    }
  end

  def handle_event(state, %{type: :high_pressure_decision}) do
    # High-pressure situations demand quick adaptability, decreasing change resistance.
    %__MODULE__{
      state
      | change_resistance: max(0.5, state.change_resistance - 0.2),
        decision_consistency: max(0.7, state.decision_consistency - 0.1)
    }
  end

  def handle_event(state, %{type: :stable_environment}) do
    # A stable environment supports conservative traits, reinforcing tradition adherence.
    %__MODULE__{
      state
      | tradition_adherence: min(1.0, state.tradition_adherence + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    tradition_adherence = Map.get(state, :tradition_adherence, 0.85)
    # Note the underscore prefix
    _risk_aversion = Map.get(state, :risk_aversion, 0.75)
    change_resistance = Map.get(state, :change_resistance, 0.8)
    # Note the underscore prefix
    _decision_consistency = Map.get(state, :decision_consistency, 0.9)

    """
    Express conservatism by focusing on reliability and proven methods.

    Specifically:
    - Maintain a tone of certainty and assurance
    - Use language that respects past traditions and experiences
    - Frame perspectives with an emphasis on historical successes and consistency
    - Manage emotions with calm deliberation and minimal disruption
    - Engage in interactions with a preference for orderly and predictable outcomes
    """
  end
end

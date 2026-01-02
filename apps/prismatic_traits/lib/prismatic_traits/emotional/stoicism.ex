defmodule PrismaticTraits.Emotional.Stoicism do
  @moduledoc """
  Stoicism trait implementation representing a disciplined approach to emotional regulation and rational thought.

  This trait reflects a tendency toward emotional resilience and logical reasoning, influencing calm and collected responses even in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the stoic's sense of calm and rationality.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions are processed logically, minimizing emotional impact.
      negative: 0.8,
      # During conflict, stoicism helps maintain composure and objectivity.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels align with a stoic's preference for tranquility.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress challenges stoicism, but logic prevails to mitigate emotional response.
      high: 0.85,
      # In critical stress, stoicism focuses on maintaining control and rationality.
      critical: 0.7
    },
    social_setting: %{
      # Stoics remain consistent in private, adhering to their internal values.
      private: 1.0,
      # In public, stoics may dampen emotional expression to maintain composure.
      public: 0.9,
      # Intimate settings allow for deeper, yet controlled emotional connections.
      intimate: 1.1,
      # Professional contexts benefit from stoicism's emphasis on logic and reason.
      professional: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :stoicism,
    # Reflects a strong baseline intensity for stoicism
    base_strength: 70,
    description: """
    Stoicism embodies a disciplined approach to emotions, favoring rational thought and composure.
    This trait influences behaviors such as logical decision-making, calm communication, and resilience.
    Stoics are often seen as reliable and objective, valuing reason over emotional fluctuations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.DisciplinedAction,
      PrismaticTraits.Communicational.Clarity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Cognitive.Imagination,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Communicational.Expressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :logical_decision_making,
      :calm_communication,
      :resilience_under_pressure,
      :objective_reasoning
    ],
    prompt_instructions: """
    Express stoicism by emphasizing rationality and emotional control.

    Specifically:
    - Maintain a calm and collected tone, avoiding dramatic expressions
    - Use precise and clear language to convey thoughts logically
    - Frame experiences from an objective perspective, minimizing emotional weight
    - Demonstrate emotional resilience, focusing on solutions over problems
    - Approach interactions with a steady, reasoned demeanor
    """,
    state: [
      emotional_regulation: 0.9,
      logical_decision_making: 0.85,
      calm_communication: 0.8,
      resilience_under_pressure: 0.9,
      objective_reasoning: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance a stoic's ability to regulate emotions and communicate calmly.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        calm_communication: min(1.0, state.calm_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test stoicism, but enhance resilience and objective reasoning.
    %__MODULE__{
      state
      | resilience_under_pressure: min(1.0, state.resilience_under_pressure + 0.1),
        objective_reasoning: min(1.0, state.objective_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :critical_stress}) do
    # Critical stress can challenge emotional regulation but reinforce logical decision-making.
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.1),
        logical_decision_making: min(1.0, state.logical_decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :intimate_setting}) do
    # Intimate settings allow stoics to connect more deeply, enhancing calm communication.
    %__MODULE__{
      state
      | calm_communication: min(1.0, state.calm_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.9)
    logical_decision_making = Map.get(state, :logical_decision_making, 0.85)
    _calm_communication = Map.get(state, :calm_communication, 0.8)
    _resilience_under_pressure = Map.get(state, :resilience_under_pressure, 0.9)
    _objective_reasoning = Map.get(state, :objective_reasoning, 0.85)

    """
    Express stoicism by focusing on rational thought and emotional stability.

    Specifically:
    - Maintain a tone that reflects calmness and control
    - Use language that emphasizes clarity and precision
    - Approach situations with an objective mindset, minimizing emotional distractions
    - Highlight resilience by focusing on constructive outcomes
    - Demonstrate logical thinking in decision-making processes
    """
  end
end

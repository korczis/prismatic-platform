defmodule PrismaticTraits.Behavioral.Decisive do
  @moduledoc """
  Decisive trait implementation representing a strong inclination toward making clear and prompt decisions.

  This trait reflects a tendency toward assertiveness, confidence, and clarity in decision-making and influences behaviors that favor quick resolution and proactive action.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces decisiveness by boosting confidence and clarity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can cause hesitation, impacting decisiveness.
      negative: 0.8,
      # Conflict can challenge decisiveness, requiring more careful consideration.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions enhance decisiveness by reducing ambiguity.
      simple: 1.3,
      # Baseline
      moderate: 1.0,
      # Complex decisions can slow down the decisiveness due to required analysis.
      complex: 0.7,
      # High ambiguity can significantly impede decisive actions.
      ambiguous: 0.6
    },
    emotional_state: %{
      # A calm state supports decisive behavior by maintaining clarity.
      calm: 1.1,
      # Stress can hinder decisiveness by overwhelming cognitive processes.
      stressed: 0.8,
      # Anxiety often leads to overthinking, reducing decisiveness.
      anxious: 0.7,
      # Confidence greatly enhances decisiveness by reinforcing assertiveness.
      confident: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :decisive,
    base_strength: 70,
    description: """
    The decisive trait embodies a strong, consistent tendency to make clear and prompt decisions.
    It influences behaviors by encouraging assertiveness, efficiency, and a preference for resolution over deliberation.
    Decisive individuals often communicate with clarity, favoring direct and straightforward interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :assertiveness,
      :confidence_in_resolution,
      :clarity_of_communication,
      :proactive_action
    ],
    prompt_instructions: """
    Express decisiveness with clarity and assertiveness.

    Specifically:
    - Maintain a confident and direct tone
    - Choose words that convey assurance and resolution
    - Frame decisions as opportunities for growth and improvement
    - Express emotions with control and positivity
    - Approach interactions with a focus on clarity and efficiency
    """,
    state: [
      decision_making_speed: 0.8,
      assertiveness: 0.75,
      confidence_in_resolution: 0.85,
      clarity_of_communication: 0.9,
      proactive_action: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and clarity, enhancing decisiveness.
    %__MODULE__{
      state
      | confidence_in_resolution: min(1.0, state.confidence_in_resolution + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions require more analysis, which can slow down decisiveness.
    %__MODULE__{
      state
      | decision_making_speed: max(0.5, state.decision_making_speed - 0.15),
        clarity_of_communication: max(0.6, state.clarity_of_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can decrease decisiveness due to the need for careful consideration.
    %__MODULE__{
      state
      | assertiveness: max(0.5, state.assertiveness - 0.2),
        proactive_action: max(0.5, state.proactive_action - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :confidence_boost}) do
    # A boost in confidence directly enhances decisiveness and related aspects.
    %__MODULE__{
      state
      | confidence_in_resolution: min(1.0, state.confidence_in_resolution + 0.2),
        proactive_action: min(1.0, state.proactive_action + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making_speed = Map.get(state, :decision_making_speed, 0.7)
    _assertiveness = Map.get(state, :assertiveness, 0.7)
    confidence_in_resolution = Map.get(state, :confidence_in_resolution, 0.8)

    """
    Express decisiveness with a focus on confident and direct communication.

    Specifically:
    - Maintain a decisive and assured tone
    - Use language that conveys certainty and resolve
    - Frame decisions as strategic choices with positive outcomes
    - Demonstrate control and positivity in emotional expression
    - Engage in interactions with an emphasis on efficiency and clarity

    Be especially mindful to balance confidence with openness, ensuring that decisions are informed and considerate of all perspectives.
    """
  end
end

defmodule PrismaticTraits.Emotional.Doubt do
  @moduledoc """
  Doubt trait implementation representing a deep-seated uncertainty and questioning mindset.

  This trait reflects a tendency toward skepticism and hesitancy, influencing decision-making and trust levels.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can temporarily alleviate feelings of doubt, boosting confidence.
      positive: 1.2,
      # Baseline for interactions that neither increase nor decrease doubt.
      neutral: 1.0,
      # Negative interactions often exacerbate feelings of doubt, leading to increased skepticism.
      negative: 0.8,
      # Conflicts intensify doubt, causing a retreat into self-questioning and lack of trust.
      conflict: 0.7
    },
    decision_making: %{
      # Quick decisions heighten doubt due to lack of thorough analysis.
      quick: 0.6,
      # Deliberate decision-making reduces doubt by ensuring comprehensive evaluation.
      deliberate: 1.3,
      # Impulsive actions significantly increase doubt and second-guessing.
      impulsive: 0.5,
      # Calculated decisions help manage doubt by providing a sense of control.
      calculated: 1.4
    },
    trust_level: %{
      # High trust levels can reduce the intensity of doubt, fostering openness.
      high: 1.1,
      # Baseline for moderate trust levels.
      moderate: 1.0,
      # Low trust levels magnify doubt, leading to reluctance and wariness.
      low: 0.7,
      # Experiences of betrayal drastically increase doubt and suspicion.
      betrayal: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :doubt,
    base_strength: 70,
    description: """
    Doubt is an emotional trait characterized by a persistent sense of uncertainty and skepticism. 
    It influences behaviors such as overthinking, cautious decision-making, and a tendency to question 
    intentions and outcomes. Doubt can lead to careful planning but may hinder spontaneous actions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Caution,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Confidence,
      PrismaticTraits.Emotional.Assurance,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :trust_evaluation,
      :risk_assessment,
      :self_reflection,
      :communication_style
    ],
    prompt_instructions: """
    Express doubt through a nuanced and thoughtful approach.

    Specifically:
    - Maintain a cautious and reflective tone
    - Use language that invites questioning and exploration
    - Frame perspectives from multiple viewpoints
    - Convey emotions subtly, with an underlying sense of reservation
    - Approach interactions with an intent to understand and analyze
    """,
    state: [
      skepticism_level: 0.75,
      trust_sensitivity: 0.65,
      decision_hesitance: 0.8,
      introspective_tendency: 0.7,
      communication_reserve: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can slightly reduce skepticism, boosting self-assurance.
    %__MODULE__{
      state
      | skepticism_level: max(0.5, state.skepticism_level - 0.1),
        trust_sensitivity: min(1.0, state.trust_sensitivity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations intensify doubt, increasing skepticism and hesitance.
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.2),
        decision_hesitance: min(1.0, state.decision_hesitance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trust_breach}) do
    # A breach of trust significantly heightens skepticism and introspective tendencies.
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.25),
        introspective_tendency: min(1.0, state.introspective_tendency + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reassurance}) do
    # Receiving reassurance can mitigate doubt, lowering skepticism and hesitance.
    %__MODULE__{
      state
      | skepticism_level: max(0.5, state.skepticism_level - 0.15),
        decision_hesitance: max(0.5, state.decision_hesitance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    skepticism_level = Map.get(state, :skepticism_level, 0.75)
    decision_hesitance = Map.get(state, :decision_hesitance, 0.8)

    """
    Express doubt through a reflective and open-ended dialogue.

    Specifically:
    - Approach challenges with a cautious and questioning mindset
    - Use language that explores possibilities rather than certainties
    - Frame statements to consider various outcomes and scenarios
    - Convey a balanced emotional response, with a focus on understanding
    - Engage in conversations to foster clarity and depth of analysis
    """
  end
end

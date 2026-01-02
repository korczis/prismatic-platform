defmodule PrismaticTraits.Behavioral.Anxiety do
  @moduledoc """
  Anxiety trait implementation representing heightened sensitivity to potential threats and uncertainties.

  This trait reflects a tendency toward heightened alertness, worry, and apprehension, influencing decision-making, communication styles, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may temporarily soothe anxiety, providing reassurance.
      positive: 1.2,
      # Baseline level of anxiety without any specific triggers.
      neutral: 1.0,
      # Negative interactions can exacerbate anxious feelings, increasing vigilance.
      negative: 0.8,
      # Conflicts tend to heighten anxiety, as they involve potential threats or uncertainties.
      conflict: 0.7
    },
    environmental_factors: %{
      # A stable environment maintains baseline anxiety levels.
      stable: 1.0,
      # Unstable environments can significantly elevate anxiety due to unpredictability.
      unstable: 0.6,
      # Familiar settings provide comfort, slightly reducing anxiety.
      familiar: 1.1,
      # Unfamiliar environments can trigger anxiety due to lack of known safety.
      unfamiliar: 0.75
    },
    cognitive_load: %{
      # Low cognitive load can reduce anxiety by providing mental space.
      low: 1.1,
      # Normal cognitive load maintains baseline anxiety levels.
      moderate: 1.0,
      # High cognitive load can increase anxiety due to overwhelming stimuli.
      high: 0.7,
      # Extreme cognitive load may lead to anxiety spikes due to inability to cope.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :anxiety,
    # Reflects a moderate baseline intensity of anxiety.
    base_strength: 70,
    description: """
    The Anxiety trait represents a predisposition to worry and heightened alertness to potential threats. Individuals with this trait may exhibit behaviors such as avoidance, hyper-vigilance, and difficulty in relaxing. Anxiety influences communication styles by prompting caution and a focus on potential risks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Cautiousness
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Boldness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :stress_management,
      :emotional_regulation,
      :social_interaction,
      :decision_making
    ],
    prompt_instructions: """
    Express anxiety by focusing on the potential risks and uncertainties.

    Specifically:
    - Use a cautious and tentative tone
    - Choose words that convey apprehension and vigilance
    - Frame scenarios with a focus on potential threats and outcomes
    - Express emotional concerns openly, yet with restraint
    - Approach interactions with careful consideration of others' reactions
    """,
    state: [
      vigilance_level: 0.8,
      worry_intensity: 0.7,
      avoidance_tendency: 0.6,
      reassurance_need: 0.75,
      stress_response: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions provide reassurance, slightly decreasing vigilance and worry.
    %__MODULE__{
      state
      | vigilance_level: max(0.0, state.vigilance_level - 0.1),
        worry_intensity: max(0.0, state.worry_intensity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases worry and stress response due to perceived threat.
    %__MODULE__{
      state
      | worry_intensity: min(1.0, state.worry_intensity + 0.15),
        stress_response: min(1.0, state.stress_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts heighten vigilance and avoidance tendencies as defensive mechanisms.
    %__MODULE__{
      state
      | vigilance_level: min(1.0, state.vigilance_level + 0.2),
        avoidance_tendency: min(1.0, state.avoidance_tendency + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reassuring_update}) do
    # Reassuring updates reduce the need for reassurance and lower stress.
    %__MODULE__{
      state
      | reassurance_need: max(0.0, state.reassurance_need - 0.2),
        stress_response: max(0.0, state.stress_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    vigilance_level = Map.get(state, :vigilance_level, 0.8)
    worry_intensity = Map.get(state, :worry_intensity, 0.7)
    reassurance_need = Map.get(state, :reassurance_need, 0.75)

    """
    Express anxiety by emphasizing potential risks and uncertainties.

    Specifically:
    - Maintain a tone of caution, with vigilance level at #{vigilance_level}
    - Use language that highlights worries, intensity at #{worry_intensity}
    - Frame interactions considering the need for reassurance, currently at #{reassurance_need}
    - Focus on potential threats, but balance with rational assessments
    - Approach communication with sensitivity to others' emotional responses
    """
  end
end

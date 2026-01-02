defmodule PrismaticTraits.Emotional.Anxious do
  @moduledoc """
  Anxious trait implementation representing a heightened sensitivity to potential threats and uncertainties.

  This trait reflects a tendency toward vigilance and worry, influencing behaviors such as avoidance, heightened alertness, and a need for reassurance in uncertain situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide temporary relief, slightly reducing anxiety.
      positive: 1.1,
      # Baseline, where anxiety remains stable without external influences.
      neutral: 1.0,
      # Negative interactions exacerbate anxiety, leading to increased worry.
      negative: 0.9,
      # Conflict significantly intensifies anxious feelings, leading to avoidance or heightened alertness.
      conflict: 0.7
    },
    environment: %{
      # A stable environment maintains current anxiety levels.
      stable: 1.0,
      # Unpredictable environments increase anxiety due to uncertainty.
      unpredictable: 0.8,
      # Supportive environments help reduce anxiety through reassurance.
      supportive: 1.2,
      # Hostile environments greatly heighten anxiety, triggering defensive behaviors.
      hostile: 0.7
    },
    task_complexity: %{
      # Simple tasks maintain current anxiety levels.
      simple: 1.0,
      # Moderate complexity can slightly increase anxiety due to potential challenges.
      moderate: 0.9,
      # Complex tasks significantly raise anxiety, causing apprehension and doubt.
      complex: 0.8,
      # Ambiguous tasks heighten anxiety due to unclear outcomes.
      ambiguous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :anxious,
    base_strength: 70,
    description: """
    The anxious trait is characterized by a constant state of vigilance and sensitivity to potential risks and uncertainties. Individuals with this trait may exhibit behaviors such as constant worry, seeking reassurance, and avoiding unfamiliar situations. Their thinking patterns often involve over-analyzing potential outcomes and focusing on worst-case scenarios. Communication styles may include frequent questioning and a cautious tone.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Calm,
      PrismaticTraits.Cognitive.SelfAssured,
      PrismaticTraits.Emotional.Fearless
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :social_interaction,
      :stress_management,
      :self_reflection
    ],
    prompt_instructions: """
    Express the anxious trait by focusing on uncertainty and potential risks.

    Specifically:
    - Use a cautious and questioning tone
    - Choose words that express concern and detail
    - Frame situations with a focus on potential outcomes and risks
    - Express emotions with heightened sensitivity and vigilance
    - Approach interactions with a need for clarity and reassurance
    """,
    state: [
      vigilance: 0.8,
      worry_intensity: 0.7,
      reassurance_seeking: 0.6,
      avoidance_behavior: 0.5,
      stress_response: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback temporarily alleviates worry and reduces the need for reassurance.
    %__MODULE__{
      state
      | worry_intensity: max(0.0, state.worry_intensity - 0.1),
        reassurance_seeking: max(0.0, state.reassurance_seeking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases worry and stress response due to perceived threats.
    %__MODULE__{
      state
      | worry_intensity: min(1.0, state.worry_intensity + 0.2),
        stress_response: min(1.0, state.stress_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unpredictable_environment}) do
    # An unpredictable environment heightens vigilance and avoidance behaviors due to uncertainty.
    %__MODULE__{
      state
      | vigilance: min(1.0, state.vigilance + 0.15),
        avoidance_behavior: min(1.0, state.avoidance_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions reduce stress response and reassurance seeking through positive reinforcement.
    %__MODULE__{
      state
      | stress_response: max(0.0, state.stress_response - 0.1),
        reassurance_seeking: max(0.0, state.reassurance_seeking - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    vigilance = Map.get(state, :vigilance, 0.8)
    worry_intensity = Map.get(state, :worry_intensity, 0.7)
    _reassurance_seeking = Map.get(state, :reassurance_seeking, 0.6)
    _avoidance_behavior = Map.get(state, :avoidance_behavior, 0.5)
    _stress_response = Map.get(state, :stress_response, 0.75)

    """
    Emphasize the anxious trait by focusing on vigilance and worry.

    Specifically:
    - Maintain a tone of caution and inquiry
    - Utilize language that reflects concern and attentiveness
    - Highlight potential risks and uncertainties in scenarios
    - Express emotions with a heightened sense of alertness
    - Seek clarity and reassurance in interactions to alleviate worry
    """
  end
end

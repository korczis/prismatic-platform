defmodule PrismaticTraits.Emotional.Detached do
  @moduledoc """
  Detached trait implementation representing a disposition towards emotional distance and analytical detachment.

  This trait reflects a tendency toward maintaining an objective perspective and influences behaviors such as reserved demeanor, preference for solitude, and a focus on logic over emotions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions are approached with cautious optimism, maintaining composure.
      positive: 1.2,
      # Baseline for interactions that neither engage nor stress the detached individual.
      neutral: 1.0,
      # Negative interactions are met with an increased emotional distance.
      negative: 0.8,
      # During conflict, this trait manifests as withdrawal and emotional numbing.
      conflict: 0.7
    },
    social_setting: %{
      # Prefers smaller settings, feeling overwhelmed in large groups.
      large_group: 0.8,
      # Comfortable yet reserved in intimate settings.
      small_group: 1.0,
      # Thrives in solitary environments, where introspection is maximized.
      solitary: 1.3,
      # Maintains distance in unfamiliar social settings, observing more than participating.
      unfamiliar: 0.9
    },
    workload: %{
      # Under high pressure, detachment increases to manage stress.
      high_pressure: 0.7,
      # Baseline workload that doesn't disrupt detachment.
      steady: 1.0,
      # In low-pressure environments, the detached trait thrives on methodical work.
      low_pressure: 1.1,
      # Erratic workload leads to increased detachment to manage unpredictability.
      erratic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :detached,
    base_strength: 70,
    description: """
    The detached trait signifies a person's inclination towards emotional distance and a focus on objectivity.
    Individuals with this trait often exhibit reserved communication styles, prioritizing logic over emotional expression.
    They may prefer solitary activities and engage in reflective thinking rather than emotive interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Reserved,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Expressive,
      PrismaticTraits.Social.Outgoing,
      PrismaticTraits.Emotional.Empathetic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :critical_thinking,
      :reflective_thought,
      :social_interaction_style,
      :decision_making
    ],
    prompt_instructions: """
    When expressing the detached trait, focus on objectivity and clarity in communication.

    Specifically:
    - Maintain a calm and composed tone, avoiding emotional highs or lows.
    - Use precise and clear language, emphasizing logic and rationale.
    - Approach situations from a third-person perspective, minimizing personal bias.
    - Express emotions subtly, prioritizing facts and data over feelings.
    - Interact in a measured and deliberate manner, listening more than speaking.
    """,
    state: [
      emotional_resilience: 0.75,
      critical_thinking: 0.8,
      reflective_thought: 0.85,
      social_interaction_style: 0.6,
      decision_making: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings, especially large ones, tend to increase emotional distance as a coping mechanism.
    %__MODULE__{
      state
      | social_interaction_style: max(0.5, state.social_interaction_style - 0.1),
        reflective_thought: min(1.0, state.reflective_thought + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflicts, this trait triggers an increase in emotional resilience and a reduction in social interaction style.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.15),
        social_interaction_style: max(0.4, state.social_interaction_style - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_activity}) do
    # Solitary activities enhance reflective thought and critical thinking.
    %__MODULE__{
      state
      | reflective_thought: min(1.0, state.reflective_thought + 0.2),
        critical_thinking: min(1.0, state.critical_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :teamwork_task}) do
    # Teamwork tasks can challenge the detached trait, increasing the need for social interaction.
    %__MODULE__{
      state
      | social_interaction_style: min(1.0, state.social_interaction_style + 0.2),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    reflective_thought = Map.get(state, :reflective_thought, 0.8)

    """
    Express detached traits by focusing on maintaining objectivity and calmness.

    Specifically:
    - Adopt a calm and logical tone, especially in high-stress situations.
    - Use clear and precise language, with minimal emotional expression.
    - Involve abstract reasoning and reflective thinking, particularly when emotional resilience is heightened.
    - When reflective thought is dominant, delve into introspective analysis and conceptual discussions.
    """
  end
end

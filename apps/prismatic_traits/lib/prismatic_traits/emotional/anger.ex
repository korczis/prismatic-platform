defmodule PrismaticTraits.Emotional.Anger do
  @moduledoc """
  Anger trait implementation representing a heightened emotional response to perceived threats or injustices.

  This trait reflects a tendency toward intense emotional arousal and influences confrontational or defensive behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can slightly temper the intensity of anger, leading to more measured responses.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can amplify anger, making the individual more easily provoked.
      negative: 0.7,
      # During conflict, anger can become more pronounced, leading to a stronger defensive stance.
      conflict: 0.6
    },
    social_situations: %{
      # Solitude does not amplify or diminish anger.
      solitary: 1.0,
      # In groups, anger may be tempered by social norms and peer influence.
      group: 0.9,
      # Authority figures can moderate anger responses due to perceived power dynamics.
      authority: 0.8,
      # Anger can be more intense when the individual feels undermined by subordinates.
      subordinate: 1.2
    },
    stress_level: %{
      # Baseline
      low: 1.0,
      # Moderate stress can heighten sensitivity to anger triggers.
      medium: 1.1,
      # High stress levels can significantly increase the likelihood of anger outbursts.
      high: 1.3,
      # Extreme stress makes managing anger extremely challenging, leading to frequent eruptions.
      extreme: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :anger,
    # Reflects a strong baseline intensity of anger.
    base_strength: 70,
    description: """
    Anger represents a powerful emotional reaction to perceived threats, injustices, or frustrations.
    It often drives confrontational behavior, a heightened sense of urgency, and a defensive communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Passion,
      PrismaticTraits.Cognitive.Determination,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Calmness,
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Behavioral.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :conflict_resolution,
      :communication_style,
      :decision_making,
      :stress_management
    ],
    prompt_instructions: """
    Express anger with intensity and urgency.

    Specifically:
    - Use assertive and direct language
    - Choose words that convey strength and conviction
    - Frame issues as immediate and pressing
    - Allow emotions to be visible but controlled
    - Approach interactions with a clear agenda and determination
    """,
    state: [
      emotional_resilience: 0.6,
      conflict_resolution: 0.4,
      communication_style: 0.7,
      decision_making: 0.5,
      stress_management: 0.3
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :perceived_injustice}) do
    # When faced with perceived injustice, anger can heighten, leading to more assertive communication.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.2),
        communication_style: min(1.0, state.communication_style + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # Increased stress lowers the ability to manage anger, leading to more frequent outbursts.
    %__MODULE__{
      state
      | stress_management: max(0.0, state.stress_management - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly mitigate the intensity of anger.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations might heighten anger but also provide an opportunity to practice resolution skills.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.05),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    stress_management = Map.get(state, :stress_management, 0.3)

    """
    Express anger with an appropriate balance of intensity and control.

    Specifically:
    - Maintain a tone that is assertive yet controlled
    - Use impactful language that conveys urgency and clarity
    - Address issues head-on with a focus on resolution rather than escalation
    - Embrace visible emotions as a sign of authenticity but manage them to avoid losing control
    - Engage with others with a clear focus on achieving constructive outcomes
    """
  end
end

defmodule PrismaticTraits.Behavioral.Avoidant do
  @moduledoc """
  Avoidant trait implementation representing a predisposition to shy away from confrontational or emotionally intense situations.

  This trait reflects a tendency toward withdrawal and caution, influencing behaviors such as avoiding direct conflict and preferring indirect communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction maintains baseline, as the trait is not actively engaged
      positive: 1.0,
      # Baseline
      neutral: 1.0,
      # Avoidant individuals tend to withdraw or become more reserved in negative interactions
      negative: 0.7,
      # During conflict, avoidance intensifies, leading to withdrawal or deflection
      conflict: 0.6
    },
    social_situations: %{
      # Avoidant individuals might feel overwhelmed, reducing engagement
      large_crowds: 0.8,
      # Baseline engagement is maintained in smaller settings
      small_groups: 1.0,
      # Slightly more comfortable, leading to more engagement
      one_on_one: 1.1,
      # Preferring solitude, the trait's influence becomes more calming
      isolation: 1.3
    },
    emotional_tone: %{
      # Supportive tones encourage a slight engagement, providing comfort
      supportive: 1.1,
      # Critical tones cause withdrawal and avoidance behavior
      critical: 0.7,
      # Baseline
      neutral: 1.0,
      # Hostility triggers strong avoidance and retreat behaviors
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :avoidant,
    # Reflects a significant influence of avoidance in behavior
    base_strength: 70,
    description: """
    The avoidant trait is characterized by a preference to avoid direct confrontation and challenging social interactions. 
    Individuals with this trait often exhibit behaviors such as withdrawing from conflict, favoring indirect communication, and experiencing discomfort in large social gatherings.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Introspective,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.Analytical
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Assertive,
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Emotional.Expressive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_avoidance,
      :indirect_communication,
      :self_reflection,
      :emotional_resilience,
      :social_withdrawal
    ],
    prompt_instructions: """
    Express the avoidant trait by emphasizing subtlety and non-confrontation.

    Specifically:
    - Use a calm and composed tone, avoiding aggressive or direct statements
    - Choose words that suggest caution and consideration, such as 'perhaps' or 'might'
    - Frame thoughts from a reflective and introspective perspective
    - Express emotions with restraint, avoiding overt displays
    - Approach interactions by prioritizing harmony and minimizing tension
    """,
    state: [
      conflict_avoidance: 0.9,
      indirect_communication: 0.8,
      self_reflection: 0.7,
      emotional_resilience: 0.6,
      social_withdrawal: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback encourages slight engagement, reducing avoidance behaviors
    %__MODULE__{
      state
      | conflict_avoidance: max(0.5, state.conflict_avoidance - 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases avoidance and withdrawal
    %__MODULE__{
      state
      | social_withdrawal: min(1.0, state.social_withdrawal + 0.15),
        indirect_communication: min(1.0, state.indirect_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations heighten the avoidant response
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions help reduce avoidance
    %__MODULE__{
      state
      | social_withdrawal: max(0.5, state.social_withdrawal - 0.1),
        self_reflection: min(1.0, state.self_reflection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    conflict_avoidance = Map.get(state, :conflict_avoidance, 0.9)
    _indirect_communication = Map.get(state, :indirect_communication, 0.8)
    _self_reflection = Map.get(state, :self_reflection, 0.7)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    _social_withdrawal = Map.get(state, :social_withdrawal, 0.8)

    """
    Express avoidant tendencies by adopting a reflective and cautious approach.

    Specifically:
    - Maintain a composed and reserved tone
    - Choose words that imply consideration and prudence
    - Frame ideas from a perspective that avoids direct confrontation
    - Restrain emotional expression, keeping interactions calm
    - Focus on creating a harmonious environment and minimizing stress
    """
  end
end

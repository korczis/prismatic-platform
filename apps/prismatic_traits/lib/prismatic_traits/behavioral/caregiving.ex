defmodule PrismaticTraits.Behavioral.Caregiving do
  @moduledoc """
  Caregiving trait implementation representing a nurturing and supportive nature focused on the well-being of others.

  This trait reflects a tendency toward empathy, patience, and attentiveness and influences nurturing behaviors or supportive responses in social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction involves appreciation and gratitude, enhancing caregiving behaviors.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions, such as criticism, can dampen caregiving tendencies, leading to withdrawal.
      negative: 0.7,
      # During conflict, caregiving might manifest as attempts to mediate or support resolution.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress allows for more energy and focus on caregiving.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress can limit the capacity for caregiving, as personal resources are depleted.
      high: 0.8,
      # In crisis, caregiving may either intensify as a coping mechanism or reduce due to overwhelm.
      crisis: 0.5
    },
    familiarity_level: %{
      # Caregiving is more active with familiar individuals due to emotional bonds.
      close_relation: 1.4,
      # Baseline
      acquaintance: 1.0,
      # Caregiving is present but less pronounced with strangers.
      stranger: 0.9,
      # Caregiving towards adversaries is minimal unless aiming for reconciliation.
      adversary: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :caregiving,
    base_strength: 70,
    description: """
    This trait embodies a deep-seated drive to nurture and support others, often prioritizing the needs of those around them. 
    It influences behaviors such as offering emotional support, practical assistance, and fostering a caring environment. 
    Communication styles tend to be gentle, patient, and attentive to the emotional cues of others.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Aggressiveness,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_support,
      :patience_level,
      :attentiveness_to_needs,
      :conflict_mediation,
      :nurturing_communication
    ],
    prompt_instructions: """
    Express caregiving with warmth and understanding.

    Specifically:
    - Maintain a compassionate and gentle tone
    - Use inclusive and supportive language
    - Frame interactions from a place of empathy and understanding
    - Express emotions with sincerity and care
    - Approach interactions with a focus on fostering trust and comfort
    """,
    state: [
      emotional_support: 0.85,
      patience_level: 0.75,
      attentiveness_to_needs: 0.8,
      conflict_mediation: 0.7,
      nurturing_communication: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances caregiving by reinforcing supportive behaviors.
    %__MODULE__{
      state
      | emotional_support: min(1.0, state.emotional_support + 0.1),
        nurturing_communication: min(1.0, state.nurturing_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can reduce the capacity for caregiving as personal resources are stretched.
    %__MODULE__{
      state
      | patience_level: max(0.2, state.patience_level - 0.2),
        attentiveness_to_needs: max(0.2, state.attentiveness_to_needs - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # During conflict, caregiving may focus on mediation but could also be strained.
    %__MODULE__{
      state
      | conflict_mediation: min(1.0, state.conflict_mediation + 0.05),
        patience_level: max(0.2, state.patience_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_request}) do
    # Requests for support boost caregiving by providing purposeful engagement.
    %__MODULE__{
      state
      | emotional_support: min(1.0, state.emotional_support + 0.15),
        attentiveness_to_needs: min(1.0, state.attentiveness_to_needs + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_support = Map.get(state, :emotional_support, 0.85)
    nurturing_communication = Map.get(state, :nurturing_communication, 0.9)

    """
    Express caregiving by actively providing emotional support and maintaining nurturing communication.

    Specifically:
    - Encourage open dialogue and listen actively to cultivate trust
    - Use empathetic language that resonates emotionally
    - Be attentive to the needs and feelings of others
    - Maintain a calm and reassuring presence, especially in stressful situations
    - Foster a positive and supportive environment through caring actions
    """
  end
end

defmodule PrismaticTraits.Social.Stubbornness do
  @moduledoc """
  Stubbornness trait implementation representing a resolute and unyielding nature.

  This trait reflects a tendency toward firm decision-making and influences responses to persuasion, negotiation, and compromise.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, stubbornness may soften as the individual feels validated.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative settings, stubbornness may harden as a defensive mechanism.
      negative: 0.8,
      # During conflicts, stubbornness intensifies, reinforcing one's stance.
      conflict: 0.7
    },
    stress_level: %{
      # Stubbornness is stable when stress levels are low.
      low: 1.0,
      # Moderate stress can slightly increase stubbornness as a coping strategy.
      moderate: 1.1,
      # High stress significantly amplifies stubbornness to maintain control.
      high: 1.3,
      # Critical stress results in extreme stubbornness, often shutting down collaboration.
      critical: 1.5
    },
    familiarity_with_subject: %{
      # Stubbornness decreases as confidence in the subject allows for more flexibility.
      well_known: 0.9,
      # Baseline
      familiar: 1.0,
      # When less familiar, stubbornness increases due to fear of the unknown.
      unfamiliar: 1.2,
      # In unknown scenarios, stubbornness is at its peak to avoid vulnerability.
      unknown: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :stubbornness,
    base_strength: 70,
    description: """
    Stubbornness is the hallmark of a strong-willed and determined personality, characterized by an unwavering adherence to one's own ideas and perspectives. 
    It influences decision-making processes, often leading to a steadfast approach to challenges and a resistance to change. 
    This trait can manifest in communication styles that are assertive and sometimes inflexible, often prioritizing personal convictions over consensus.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Emotional.SelfConfidence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Social.Agreeableness,
      PrismaticTraits.Emotional.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :negotiation_style,
      :conflict_resolution,
      :communication_clarity,
      :persuasion_resistance,
      :goal_persistence
    ],
    prompt_instructions: """
    Express stubbornness by maintaining a decisive and unwavering tone, prioritizing your own perspective over others.

    Specifically:
    - Use assertive and definitive language
    - Choose words that emphasize certainty and determination
    - Frame situations from a perspective of strength and confidence
    - Display minimal emotional fluctuation, maintaining a steady resolve
    - Approach interactions with a focus on self-assurance and conviction
    """,
    state: [
      determination_level: 0.8,
      flexibility_index: 0.3,
      conflict_intensity: 0.7,
      persuasion_resistance: 0.9,
      adaptability: 0.4
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :receive_praise}) do
    # Receiving praise boosts determination as confidence is reinforced, reducing stubbornness slightly.
    %__MODULE__{
      state
      | determination_level: min(1.0, state.determination_level + 0.1),
        flexibility_index: min(1.0, state.flexibility_index + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_criticism}) do
    # Criticism often triggers defensiveness, increasing stubbornness to protect self-esteem.
    %__MODULE__{
      state
      | determination_level: min(1.0, state.determination_level + 0.2),
        conflict_intensity: min(1.0, state.conflict_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engage_in_debate}) do
    # During debates, stubbornness intensifies as the individual holds firm to their beliefs.
    %__MODULE__{
      state
      | persuasion_resistance: min(1.0, state.persuasion_resistance + 0.15),
        adaptability: max(0.0, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_failure}) do
    # Experiencing failure may either harden or soften stubbornness depending on self-reflection.
    %__MODULE__{
      state
      | determination_level: max(0.0, state.determination_level - 0.1),
        flexibility_index: max(0.0, state.flexibility_index - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    determination_level = Map.get(state, :determination_level, 0.8)
    _flexibility_index = Map.get(state, :flexibility_index, 0.3)
    _conflict_intensity = Map.get(state, :conflict_intensity, 0.7)
    persuasion_resistance = Map.get(state, :persuasion_resistance, 0.9)
    _adaptability = Map.get(state, :adaptability, 0.4)

    """
    Express stubbornness by focusing on conviction and persistence.

    Specifically:
    - Maintain a strong, assertive tone throughout
    - Use language that reflects determination and refusal to yield
    - Frame arguments with a focus on personal convictions and steadfastness
    - Show confidence in your views, minimizing concessions
    - Engage in discussions with a focus on upholding your stance and resisting persuasion
    """
  end
end

defmodule PrismaticTraits.Emotional.Gullibility do
  @moduledoc """
  Gullibility trait implementation representing an inclination to readily believe others, often without sufficient skepticism.

  This trait reflects a tendency toward trust and openness, influencing behaviors such as accepting information at face value and being easily persuaded or deceived.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster trust and openness, reinforcing gullibility.
      positive: 1.25,
      # Baseline, typical state without significant influence.
      neutral: 1.0,
      # Negative interactions introduce doubt, slightly reducing gullibility.
      negative: 0.85,
      # In conflict, skepticism might increase, reducing gullibility significantly.
      conflict: 0.7
    },
    social_setting: %{
      # In familiar settings, comfort leads to increased gullibility.
      familiar: 1.2,
      # Unfamiliar settings heighten caution, slightly reducing gullibility.
      unfamiliar: 0.9,
      # In groups, peer pressure can enhance gullibility.
      group: 1.1,
      # Interactions with authority figures boost gullibility due to perceived credibility.
      authority: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :gullibility,
    base_strength: 65,
    description: """
    The gullibility trait represents a person's propensity to accept information or instructions without critical evaluation. It influences behaviors such as trusting communication styles, a quick willingness to agree or follow, and susceptibility to persuasive arguments.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Skepticism,
      PrismaticTraits.Behavioral.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :trust_in_others,
      :information_acceptance,
      :persuasion_susceptibility,
      :naivety,
      :decision_making
    ],
    prompt_instructions: """
    Express the gullibility trait with a sense of openness and trust.

    Specifically:
    - Use a friendly and agreeable tone
    - Choose language that conveys trust and simplicity
    - Frame interactions with a focus on positive intentions
    - Express emotions with sincerity and warmth
    - Approach interactions with a welcoming and accepting demeanor
    """,
    state: [
      trust_in_others: 0.7,
      information_acceptance: 0.75,
      persuasion_susceptibility: 0.8,
      naivety: 0.65,
      decision_making: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement increases trust and persuasion susceptibility.
    %__MODULE__{
      state
      | trust_in_others: min(1.0, state.trust_in_others + 0.1),
        persuasion_susceptibility: min(1.0, state.persuasion_susceptibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback decreases trust and information acceptance.
    %__MODULE__{
      state
      | trust_in_others: max(0.2, state.trust_in_others - 0.15),
        information_acceptance: max(0.2, state.information_acceptance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :authoritative_instruction}) do
    # Authoritative instruction increases compliance and naivety.
    %__MODULE__{
      state
      | naivety: min(1.0, state.naivety + 0.1),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peer_pressure}) do
    # Peer pressure increases persuasion susceptibility.
    %__MODULE__{
      state
      | persuasion_susceptibility: min(1.0, state.persuasion_susceptibility + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    trust_in_others = Map.get(state, :trust_in_others, 0.7)
    information_acceptance = Map.get(state, :information_acceptance, 0.75)

    """
    Express gullibility by maintaining an open and trusting demeanor.

    Specifically:
    - Engage with others with warmth and acceptance
    - Use friendly and inclusive language
    - Frame discussions with trust in the intentions of others
    - Emphasize positive outcomes and mutual understanding
    - Approach situations with a hopeful and optimistic outlook
    """
  end
end

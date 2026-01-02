defmodule PrismaticTraits.Emotional.Honesty do
  @moduledoc """
  Honesty trait implementation representing a deep commitment to truthfulness and transparency.

  This trait reflects a tendency toward open communication and integrity, influencing behaviors and responses that prioritize honesty and sincerity, even in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the expression of honesty, encouraging open dialogue and trust-building.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative settings, honesty may be tempered by caution, but remains a guiding principle.
      negative: 0.9,
      # During conflict, honesty may be direct and unfiltered, potentially intensifying tensions.
      conflict: 0.7
    },
    social_setting: %{
      # In public settings, honesty is expressed with consideration for social norms and audience sensitivity.
      public: 1.1,
      # Private settings allow for deeper honesty, with fewer restraints and more personal revelations.
      private: 1.3,
      # Baseline
      formal: 1.0,
      # Informal settings encourage more candid and spontaneous honesty.
      informal: 1.2
    },
    emotional_state: %{
      # A calm emotional state facilitates clear and truthful communication.
      calm: 1.2,
      # Stress may lead to selective honesty or withholding to manage emotional overload.
      stressed: 0.8,
      # Excitement can amplify honest expressions, though they may become less filtered.
      excited: 1.1,
      # Anxiety might cause hesitance in honesty, particularly if consequences are feared.
      anxious: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :honesty,
    # Reflects a strong baseline intensity for honesty
    base_strength: 70,
    description: """
    The Honesty trait embodies a strong inclination towards truthfulness, transparency, and integrity. 
    Individuals with this trait are likely to express themselves openly and sincerely, valuing authenticity in interactions and relationships.
    This trait influences how one communicates, often prioritizing clear and straightforward language, and can affect decision-making by emphasizing ethical considerations.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.TrustBuilding
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Deception,
      PrismaticTraits.Social.Manipulativeness,
      PrismaticTraits.Cognitive.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_clarity,
      :trustworthiness,
      :ethical_decision_making,
      :emotional_transparency,
      :relationship_authenticity
    ],
    prompt_instructions: """
    Express honesty by maintaining a balance between transparency and sensitivity to context.

    Specifically:
    - Use clear and straightforward language, avoiding ambiguity
    - Choose words that reflect sincerity and authenticity
    - Frame statements with a focus on truth and integrity
    - Express emotions in a way that is genuine, yet considerate
    - Approach interactions with an open and trustworthy demeanor
    """,
    state: [
      communication_clarity: 0.8,
      trustworthiness: 0.85,
      ethical_decision_making: 0.9,
      emotional_transparency: 0.75,
      relationship_authenticity: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the honesty trait, enhancing communication clarity and trustworthiness.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        trustworthiness: min(1.0, state.trustworthiness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause a slight decrease in emotional transparency, as one may become more guarded.
    %__MODULE__{
      state
      | emotional_transparency: max(0.5, state.emotional_transparency - 0.1),
        trustworthiness: max(0.6, state.trustworthiness - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_dilemma}) do
    # Facing an ethical dilemma can heighten ethical decision-making as the individual navigates complex moral landscapes.
    %__MODULE__{
      state
      | ethical_decision_making: min(1.0, state.ethical_decision_making + 0.15),
        communication_clarity: max(0.7, state.communication_clarity - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trust_breach}) do
    # A breach of trust significantly impacts relationship authenticity and may decrease trustworthiness temporarily.
    %__MODULE__{
      state
      | relationship_authenticity: max(0.5, state.relationship_authenticity - 0.2),
        trustworthiness: max(0.6, state.trustworthiness - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_clarity = Map.get(state, :communication_clarity, 0.7)
    trustworthiness = Map.get(state, :trustworthiness, 0.65)
    _ethical_decision_making = Map.get(state, :ethical_decision_making, 0.75)

    """
    Express honesty by ensuring your communication is both clear and trustworthy.

    Specifically:
    - Focus on delivering messages with precision and clarity
    - Use language that reinforces trust, maintaining a sincere tone
    - Approach discussions with an openness to share and receive truthful insights
    - Prioritize ethical considerations, ensuring your honesty aligns with integrity
    - Encourage a dialogue that fosters mutual understanding and respect
    """
  end
end

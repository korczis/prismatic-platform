defmodule PrismaticTraits.Behavioral.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a confident and self-assured communication style.

  This trait reflects a tendency toward clear, direct expression and influences decision-making, negotiation skills, and leadership presence.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, assertiveness is reinforced, leading to clearer communication and stronger influence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, assertiveness might be perceived as aggression, slightly diminishing its effectiveness.
      negative: 0.8,
      # During conflict, assertiveness may escalate tensions, requiring careful modulation to avoid aggression.
      conflict: 0.7
    },
    social_setting: %{
      # In public settings, assertiveness is often enhanced, promoting leadership and visibility.
      public: 1.3,
      # Baseline
      private: 1.0,
      # In intimate settings, assertiveness is often softened to maintain closeness and understanding.
      intimate: 0.9,
      # In formal settings, assertiveness helps in establishing authority and clarity.
      formal: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :assertiveness,
    # Reflects a strong baseline intensity of assertiveness
    base_strength: 70,
    description: """
    Assertiveness in communication is characterized by a straightforward and confident approach. 
    It influences decision-making by encouraging clear and direct expression of thoughts and needs.
    Assertiveness shapes negotiation tactics and enhances leadership presence, facilitating effective interpersonal interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Confidence,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Passivity,
      PrismaticTraits.Cognitive.Hesitation,
      PrismaticTraits.Behavioral.Submissiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_clarity,
      :leadership_presence,
      :decision_making,
      :negotiation_skills,
      :self_expression
    ],
    prompt_instructions: """
    Express assertiveness by maintaining a balance between confidence and consideration for others.

    Specifically:
    - Use clear and precise language to convey your ideas
    - Frame your perspective from a position of self-assurance
    - Maintain a respectful tone while asserting your viewpoints
    - Display emotional control and avoid aggressive overtones
    - Approach interactions with a focus on mutual understanding and respect
    """,
    state: [
      communication_clarity: 0.85,
      leadership_presence: 0.75,
      decision_making: 0.80,
      negotiation_skills: 0.78,
      self_expression: 0.82
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances assertiveness by boosting confidence and reinforcing effective communication patterns.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        leadership_presence: min(1.0, state.leadership_presence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can challenge assertiveness by introducing self-doubt, leading to a temporary decrease in clarity and confidence.
    %__MODULE__{
      state
      | communication_clarity: max(0.5, state.communication_clarity - 0.2),
        self_expression: max(0.5, state.self_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_meeting}) do
    # High-stakes meetings require enhanced assertiveness for effective leadership and decision-making.
    %__MODULE__{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.15),
        decision_making: min(1.0, state.decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts might stress assertiveness, causing a reduction in clarity and presence if not managed carefully.
    %__MODULE__{
      state
      | communication_clarity: max(0.5, state.communication_clarity - 0.15),
        leadership_presence: max(0.5, state.leadership_presence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_clarity = Map.get(state, :communication_clarity, 0.85)
    leadership_presence = Map.get(state, :leadership_presence, 0.75)

    """
    Express assertiveness by ensuring clarity and presence in communication.

    Specifically:
    - Use precise language to articulate your thoughts with a clarity rating of #{communication_clarity}
    - Maintain a strong sense of presence in leadership situations, considering your presence score of #{leadership_presence}
    - Balance directness with empathy to foster an environment of mutual respect
    - Focus on maintaining emotional equilibrium to prevent assertiveness from being perceived as aggression
    - Engage in dialogues with the intent to understand and be understood
    """
  end
end

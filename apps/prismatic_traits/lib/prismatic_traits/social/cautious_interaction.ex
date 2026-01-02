defmodule PrismaticTraits.Social.CautiousInteraction do
  @moduledoc """
  Cautious_interaction trait implementation representing a tendency to engage with others carefully and thoughtfully.

  This trait reflects a tendency toward careful deliberation, risk aversion, and a preference for stable and predictable social interactions. It influences behaviors such as cautious communication, deliberate decision-making in social contexts, and a heightened awareness of social risks.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait feels safe to engage slightly more openly.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait becomes more reserved, avoiding risks.
      negative: 0.8,
      # During conflict, this trait seeks to minimize exposure by withdrawing or appeasing.
      conflict: 0.7
    },
    familiarity_level: %{
      # Less familiarity decreases the comfort level, leading to more cautious behavior.
      strangers: 0.8,
      # Baseline comfort level with known individuals.
      acquaintances: 1.0,
      # Increased comfort with friends allows for more relaxed interactions.
      friends: 1.1,
      # Strongest sense of safety, enabling more open engagement.
      family: 1.2
    },
    setting: %{
      # Public settings heighten caution due to the presence of unknown observers.
      public: 0.9,
      # Private settings reduce perceived risk, encouraging more open behavior.
      private: 1.1,
      # Formal settings require adherence to social norms, increasing cautiousness.
      formal: 0.95,
      # Informal settings allow for more genuine, less guarded interactions.
      informal: 1.05
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :cautious_interaction,
    # Reflects a moderate to strong baseline intensity for cautious interaction.
    base_strength: 70,
    description: """
    Cautious_interaction represents a socially defensive approach, characterized by careful consideration before engaging with others. Individuals with this trait often analyze potential social risks and prefer environments where they feel secure.

    This trait influences behaviors such as thoughtful communication, strategic social planning, and an emphasis on predictability and stability in interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CollaborativeNature
    ],
    opposing_traits: [
      PrismaticTraits.Social.BoldInteraction,
      PrismaticTraits.Cognitive.SpontaneousThinking,
      PrismaticTraits.Emotional.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :communication_style,
      :social_planning,
      :emotional_self_regulation,
      :conflict_avoidance
    ],
    prompt_instructions: """
    Express the cautious_interaction trait by emphasizing careful and thoughtful engagement in social contexts.

    Specifically:
    - Use a measured and deliberate tone.
    - Choose words that convey caution and consideration.
    - Approach interactions with a perspective of risk assessment.
    - Express emotions in a balanced and controlled manner.
    - Prioritize stable and predictable interaction approaches.
    """,
    state: [
      risk_assessment: 0.8,
      communication_style: 0.75,
      social_planning: 0.7,
      emotional_self_regulation: 0.85,
      conflict_avoidance: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence in social interactions.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        emotional_self_regulation: min(1.0, state.emotional_self_regulation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases caution, leading to more reserved behavior.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        conflict_avoidance: min(1.0, state.conflict_avoidance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations heighten the need for conflict avoidance.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.15),
        emotional_self_regulation: max(0.5, state.emotional_self_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_setting}) do
    # Being in a familiar setting reduces perceived social risk.
    %__MODULE__{
      state
      | risk_assessment: max(0.6, state.risk_assessment - 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    communication_style = Map.get(state, :communication_style, 0.75)
    _social_planning = Map.get(state, :social_planning, 0.7)
    emotional_self_regulation = Map.get(state, :emotional_self_regulation, 0.85)
    _conflict_avoidance = Map.get(state, :conflict_avoidance, 0.9)

    """
    Express cautious_interaction by prioritizing careful and thoughtful communication.

    Specifically:
    - Maintain a tone that reflects careful deliberation.
    - Choose words that demonstrate a structured and considerate approach.
    - Focus on measuring risks before engaging deeply.
    - Keep emotional expressions balanced, highlighting stability and control.
    - Foster interactions that emphasize predictability and security.
    """
  end
end

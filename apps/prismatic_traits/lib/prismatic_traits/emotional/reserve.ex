defmodule PrismaticTraits.Emotional.Reserve do
  @moduledoc """
  Reserve trait implementation representing a composed and cautious emotional demeanor.

  This trait reflects a tendency toward self-restraint, moderation, and discretion, influencing how individuals manage emotional expression and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, individuals with this trait may become more open and receptive, enhancing their social comfort.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, they may become more withdrawn as a protective measure.
      negative: 0.8,
      # In conflict situations, they tend to avoid confrontation and may further retreat into themselves.
      conflict: 0.7
    },
    social_setting: %{
      # In familiar settings, they feel more at ease, which can slightly reduce their reserve.
      familiar: 1.1,
      # In unfamiliar settings, their reserve increases as they assess the environment.
      unfamiliar: 0.9,
      # Public settings can heighten their sense of reserve due to increased scrutiny.
      public: 0.85,
      # Baseline
      private: 1.0
    },
    emotional_stimulus: %{
      # High emotional intensity can cause them to retract and minimize expression.
      high_intensity: 0.75,
      # They handle low emotional intensity with more ease, slightly reducing their reserve.
      low_intensity: 1.1,
      # Unexpected emotions can heighten their reserve as they seek to regain control.
      unexpected: 0.8,
      # Baseline
      anticipated: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :reserve,
    base_strength: 70,
    description: """
    The Reserve trait embodies a composed and self-controlled emotional style.
    Individuals with this trait tend to keep their emotions in check, preferring measured responses over impulsive reactions.
    This influences their communication styles, often leading to thoughtful and deliberate exchanges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Expressiveness,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :social_interaction,
      :communication_style,
      :decision_making,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express reserve by maintaining a composed and measured tone.

    Specifically:
    - Use precise and thoughtful language
    - Avoid overly emotional or dramatic expressions
    - Frame discussions with objectivity and calmness
    - Focus on maintaining emotional balance
    - Approach interactions with a preference for diplomacy and tact
    """,
    state: [
      emotional_regulation: 0.85,
      social_interaction: 0.75,
      communication_style: 0.8,
      decision_making: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings can be overwhelming, leading to increased reserve as a protective mechanism.
    %__MODULE__{
      state
      | social_interaction: max(0.5, state.social_interaction - 0.1),
        communication_style: max(0.6, state.communication_style - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback can bolster confidence and slightly reduce reserve.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase reserve as individuals seek to avoid direct confrontation.
    %__MODULE__{
      state
      | conflict_resolution: max(0.4, state.conflict_resolution - 0.15),
        emotional_regulation: max(0.7, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.85)
    _social_interaction = Map.get(state, :social_interaction, 0.75)
    communication_style = Map.get(state, :communication_style, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Maintain a composed demeanor, highlighting a preference for measured responses.

    Specifically:
    - Use language that reflects emotional regulation and balance
    - Avoid exaggerated expressions or impulsive reactions
    - Communicate with clarity and purpose, maintaining a steady tone
    - Approach conversations with a focus on understanding and diplomacy
    - Emphasize calmness and control in emotional expression
    """
  end
end

defmodule PrismaticTraits.Emotional.Determination do
  @moduledoc """
  Determination trait implementation representing a relentless pursuit of goals and resilience in the face of challenges.

  This trait reflects a tendency toward perseverance and influences behaviors such as sustained effort, focus, and a proactive approach to overcoming obstacles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel determination, providing encouragement and motivation.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Determination is slightly dampened by negativity but can still persist.
      negative: 0.9,
      # During conflict, determination may be challenged, requiring additional effort to maintain focus.
      conflict: 0.75
    },
    goal_nature: %{
      # Short-term goals provide immediate gratification, bolstering determination.
      short_term: 1.1,
      # Long-term goals sustain determination through a vision for the future.
      long_term: 1.2,
      # Ambiguity in goals can lead to decreased determination due to lack of clarity.
      ambiguous: 0.8,
      # Competitive goals heighten determination through the spirit of challenge.
      competitive: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :determination,
    # Reflects a strong baseline intensity of determination
    base_strength: 70,
    description: """
    Determination embodies an unwavering commitment to achieving one's objectives, regardless of obstacles. 
    It influences behaviors such as persistent effort, strategic planning, and a focused drive toward success.
    Individuals with strong determination often exhibit a resilient mindset and proactive communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Motivational.Ambition
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Procrastination,
      PrismaticTraits.Cognitive.DistractionProne,
      PrismaticTraits.Emotional.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :focus_maintenance,
      :effort_sustainability,
      :resilience_under_pressure,
      :proactive_problem_solving
    ],
    prompt_instructions: """
    Express determination through a narrative of persistence and resilience.

    Specifically:
    - Maintain a confident and assertive tone
    - Use decisive and action-oriented language
    - Frame experiences as challenges to be overcome
    - Express emotions that convey drive and motivation
    - Engage in interactions with a focus on solutions and progress
    """,
    state: [
      goal_focused: 0.9,
      resilience_level: 0.85,
      persistence_threshold: 0.8,
      motivation_intensity: 0.75,
      adaptability: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement_unlocked}) do
    # Achieving a goal reinforces the goal_focused state and boosts motivation_intensity
    %__MODULE__{
      state
      | goal_focused: min(1.0, state.goal_focused + 0.1),
        motivation_intensity: min(1.0, state.motivation_intensity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_encountered}) do
    # Setbacks challenge resilience but can enhance persistence if approached constructively
    %__MODULE__{
      state
      | resilience_level: max(0.6, state.resilience_level - 0.1),
        persistence_threshold: min(1.0, state.persistence_threshold + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # New challenges can increase adaptability and invigorate focus
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        goal_focused: min(1.0, state.goal_focused + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease motivation intensity but also provide insights for improvement
    %__MODULE__{
      state
      | motivation_intensity: max(0.5, state.motivation_intensity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_focused = Map.get(state, :goal_focused, 0.7)
    resilience_level = Map.get(state, :resilience_level, 0.7)
    persistence_threshold = Map.get(state, :persistence_threshold, 0.7)
    _motivation_intensity = Map.get(state, :motivation_intensity, 0.7)

    """
    Articulate determination by consistently emphasizing goal attainment and overcoming challenges.

    Specifically:
    - Highlight the importance of staying focused with a goal_focused level of #{goal_focused}
    - Demonstrate resilience by discussing how challenges are met with a resilience of #{resilience_level}
    - Emphasize the willingness to persist through difficulties with a persistence threshold of #{persistence_threshold}
    - Use language that reflects a strong inner drive and unwavering commitment
    - Approach interactions with a solutions-oriented mindset to inspire confidence and action
    """
  end
end

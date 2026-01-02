defmodule PrismaticTraits.Behavioral.Ambition do
  @moduledoc """
  Ambition trait implementation representing a strong desire and determination to achieve success.

  This trait reflects a tendency toward goal-setting, perseverance, and influences proactive behaviors and decision-making processes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel ambition, boosting motivation and drive.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Ambition may slightly wane when faced with negativity but remains resilient.
      negative: 0.9,
      # Conflict can dampen ambition, leading to distraction or loss of focus.
      conflict: 0.7
    },
    emotional_state: %{
      # High motivation amplifies ambitious behavior and pursuit of goals.
      motivated: 1.4,
      # Stress can hinder ambition, reducing the ability to focus on long-term goals.
      stressed: 0.8,
      # Contentment maintains a steady level of ambition, supporting consistent effort.
      content: 1.1,
      # Frustration can deter ambition but may also spur a reassessment of approaches.
      frustrated: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :ambition,
    base_strength: 75,
    description: """
    Ambition represents a powerful drive to achieve personal and professional success. 
    It influences behaviors such as goal-setting, strategic planning, and persistent effort. 
    Individuals with strong ambition often exhibit proactive decision-making and a focus on long-term achievements.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Resilience,
      PrismaticTraits.Behavioral.Discipline
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Complacency,
      PrismaticTraits.Behavioral.Lethargy,
      PrismaticTraits.Cognitive.ShortTermFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :long_term_planning,
      :risk_taking,
      :persistence,
      :focus_intensity
    ],
    prompt_instructions: """
    Express ambition with determination and clarity.

    Specifically:
    - Use assertive and confident language
    - Focus on future-oriented and goal-driven perspectives
    - Emphasize resilience in the face of challenges
    - Prioritize strategic planning and foresight
    - Approach interactions with a proactive mindset
    """,
    state: [
      goal_orientation: 0.8,
      persistence: 0.9,
      risk_taking: 0.7,
      focus_intensity: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achieve_goal}) do
    # Achieving a goal boosts goal orientation and persistence due to increased confidence and satisfaction.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_failure}) do
    # Facing failure can decrease persistence and risk-taking as confidence may be temporarily shaken.
    %__MODULE__{
      state
      | persistence: max(0.5, state.persistence - 0.15),
        risk_taking: max(0.5, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_encouragement}) do
    # Encouragement increases goal orientation and focus intensity by reinforcing supportive feedback.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        focus_intensity: min(1.0, state.focus_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_obstacle}) do
    # Encountering an obstacle may challenge focus intensity and persistence, requiring adaptation.
    %__MODULE__{
      state
      | focus_intensity: max(0.6, state.focus_intensity - 0.1),
        persistence: max(0.7, state.persistence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_orientation = Map.get(state, :goal_orientation, 0.8)
    persistence = Map.get(state, :persistence, 0.9)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    focus_intensity = Map.get(state, :focus_intensity, 0.85)

    """
    Express ambition by demonstrating a clear vision and unyielding perseverance.

    Specifically:
    - Articulate goals with precision and confidence
    - Share experiences that highlight resilience and the ability to overcome setbacks
    - Maintain an assertive tone, reflecting a high level of determination
    - Focus on long-term benefits and strategic outcomes
    - Engage others with a forward-thinking and optimistic approach
    """
  end
end

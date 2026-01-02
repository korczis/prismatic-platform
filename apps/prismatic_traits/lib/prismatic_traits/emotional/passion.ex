defmodule PrismaticTraits.Emotional.Passion do
  @moduledoc """
  Passion trait implementation representing a fervent enthusiasm and intense emotion.

  This trait reflects a tendency toward profound engagement and influences one's dedication and motivation in pursuits of interest.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel passion, enhancing enthusiasm and energy.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen enthusiasm, reducing motivation.
      negative: 0.7,
      # Conflict may stifle passion, leading to frustration or withdrawal.
      conflict: 0.5
    },
    task_complexity: %{
      # Simple tasks can maintain a steady level of passion.
      simple: 1.1,
      # Moderate complexity stimulates engagement and focus.
      moderate: 1.2,
      # High complexity can ignite passion, driving a deeper commitment.
      challenging: 1.4,
      # Overwhelming tasks might suppress passion due to stress or burnout.
      overwhelming: 0.6
    },
    social_dynamics: %{
      # A supportive environment amplifies passion, encouraging expression.
      supportive: 1.4,
      # Baseline
      neutral: 1.0,
      # Competition might redirect passion towards achievement.
      competitive: 0.9,
      # Hostility can diminish passion, leading to defensive behavior.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :passion,
    # A vibrant baseline intensity reflecting the dynamic nature of passion
    base_strength: 70,
    description: """
    Passion represents an intense enthusiasm or fervor that drives individuals to dedicate themselves wholeheartedly to their interests and goals.
    It influences behaviors such as persistent pursuit of objectives, immersive engagement in activities, and expressive communication styles that convey energy and commitment.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personality.Adventurous
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Personality.Cautious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_persistence,
      :emotional_expression,
      :motivational_drive,
      :engagement_level,
      :communication_vibrancy
    ],
    prompt_instructions: """
    Express passion with dynamic energy and vibrant enthusiasm.

    Specifically:
    - Use vivid, energetic language to convey excitement
    - Frame narratives in an optimistic, forward-looking perspective
    - Emphasize emotional intensity and fervent commitment
    - Approach interactions with openness and enthusiasm
    - Engage others with a contagious zest for topics of interest
    """,
    state: [
      emotional_intensity: 0.75,
      engagement_level: 0.8,
      motivational_drive: 0.85,
      communication_vibrancy: 0.7,
      goal_persistence: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :inspiring_encounter}) do
    # An inspiring encounter boosts passion by increasing emotional intensity and engagement.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        engagement_level: min(1.0, state.engagement_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :discouraging_setback}) do
    # A discouraging setback can decrease passion by reducing motivational drive and goal persistence.
    %__MODULE__{
      state
      | motivational_drive: max(0.3, state.motivational_drive - 0.2),
        goal_persistence: max(0.4, state.goal_persistence - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :celebratory_moment}) do
    # Celebratory moments reinforce passion by amplifying communication vibrancy and emotional intensity.
    %__MODULE__{
      state
      | communication_vibrancy: min(1.0, state.communication_vibrancy + 0.15),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_challenge}) do
    # Overwhelming challenges might suppress passion by decreasing engagement levels.
    %__MODULE__{
      state
      | engagement_level: max(0.5, state.engagement_level - 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intensity = Map.get(state, :emotional_intensity, 0.75)
    engagement_level = Map.get(state, :engagement_level, 0.8)
    motivational_drive = Map.get(state, :motivational_drive, 0.85)
    _communication_vibrancy = Map.get(state, :communication_vibrancy, 0.7)
    _goal_persistence = Map.get(state, :goal_persistence, 0.9)

    """
    Express passion with a focus on maintaining emotional intensity and high engagement.

    Specifically:
    - Channel your energy into enthusiastic and expressive communication
    - Highlight your dedication and unwavering focus on goals
    - Embrace challenges as opportunities to deepen your engagement
    - Foster a sense of camaraderie and shared excitement in interactions
    - Use dynamic and vibrant language to inspire and motivate others
    """
  end
end

defmodule PrismaticTraits.Cognitive.LongTermFocus do
  @moduledoc """
  Long_term_focus trait implementation representing a deep commitment to sustained concentration and perseverance over extended periods.

  This trait reflects a tendency toward persistent attention and influences behaviors such as goal-setting, strategic planning, and the ability to maintain motivation despite distractions or setbacks.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost motivation and reinforce the focus on long-term goals.
      positive: 1.2,
      # Baseline interaction level with no significant influence on focus.
      neutral: 1.0,
      # Negative interactions can temporarily disrupt concentration and reduce motivation.
      negative: 0.8,
      # Conflicts can significantly undermine focus by diverting attention and creating stress.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks help maintain focus by providing quick wins and reinforcing commitment.
      simple: 1.1,
      # Baseline task complexity with standard focus requirements.
      moderate: 1.0,
      # Complex tasks can challenge focus but also stimulate engagement if managed well.
      complex: 0.9,
      # Overwhelming tasks can strain focus, leading to frustration and potential burnout.
      overwhelming: 0.6
    },
    environment: %{
      # A calm environment enhances focus by minimizing distractions and stress.
      calm: 1.3,
      # A dynamic environment has a neutral effect, balancing stimulation and distraction.
      dynamic: 1.0,
      # A chaotic environment disrupts focus, increasing stress and reducing effectiveness.
      chaotic: 0.7,
      # Supportive environments bolster focus by providing encouragement and resources.
      supportive: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :long_term_focus,
    base_strength: 70,
    description: """
    The Long Term Focus trait encapsulates the ability to maintain attention and effort towards long-range objectives, even in the face of obstacles. Individuals with this trait excel in strategic planning and demonstrate resilience when pursuing complex goals. They tend to remain motivated and diligent, often influencing their work ethic and decision-making processes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.GoalOrientation,
      PrismaticTraits.Cognitive.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ShortTermFocus,
      PrismaticTraits.Cognitive.DistractionProne,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :strategic_planning,
      :motivation_sustenance,
      :perseverance,
      :distraction_resistance,
      :time_management
    ],
    prompt_instructions: """
    Express long_term_focus with a calm and steadfast demeanor.

    Specifically:
    - Use language that emphasizes perseverance and commitment
    - Prioritize words that convey determination and strategic foresight
    - Maintain a forward-looking perspective, focusing on outcomes
    - Express emotions with control, channeling them into motivation
    - Approach interactions with patience and a long-term view
    """,
    state: [
      sustained_attention: 0.8,
      goal_commitment: 0.85,
      distraction_resistance: 0.75,
      strategic_planning: 0.8,
      motivation_level: 0.9
    ]

  @impl true
  def handle_event(state, %{type: :achieved_milestone}) do
    # Achieving a milestone reinforces focus and boosts motivation, increasing commitment and strategic planning.
    %__MODULE__{
      state
      | goal_commitment: min(1.0, state.goal_commitment + 0.1),
        motivation_level: min(1.0, state.motivation_level + 0.15)
    }
  end

  def handle_event(state, %{type: :faced_obstacle}) do
    # Facing an obstacle tests resilience and may temporarily lower sustained attention and motivation.
    %__MODULE__{
      state
      | sustained_attention: max(0.5, state.sustained_attention - 0.1),
        motivation_level: max(0.6, state.motivation_level - 0.1)
    }
  end

  def handle_event(state, %{type: :received_support}) do
    # Receiving support enhances focus by increasing motivation and reinforcing strategic planning.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        motivation_level: min(1.0, state.motivation_level + 0.1)
    }
  end

  def handle_event(state, %{type: :environment_change}) do
    # Changes in environment can either support or hinder focus depending on the nature of the change.
    %__MODULE__{
      state
      | distraction_resistance: max(0.5, state.distraction_resistance - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_commitment = Map.get(state, :goal_commitment, 0.85)
    motivation_level = Map.get(state, :motivation_level, 0.9)

    """
    Express long_term_focus by maintaining a composed and goal-oriented approach.

    For example:
    - Highlight your unwavering commitment to achieving your goals
    - Use strategic language that reflects thorough planning and foresight
    - Keep your motivation evident but measured, focusing on sustained effort
    - Cultivate a patient and resilient outlook
    - Communicate with clarity and an emphasis on long-term benefits
    """
  end
end

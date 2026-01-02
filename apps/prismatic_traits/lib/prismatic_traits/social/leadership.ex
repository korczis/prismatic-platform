defmodule PrismaticTraits.Social.Leadership do
  @moduledoc """
  Leadership trait implementation representing the ability to guide and influence others effectively.

  This trait reflects a tendency toward decisiveness, vision, and motivational skills and influences decision-making, team dynamics, and conflict resolution strategies.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence and decisiveness in leadership.
      positive: 1.2,
      # Baseline level where no significant impact is observed.
      neutral: 1.0,
      # Negative interactions might cause self-doubt, reducing effectiveness.
      negative: 0.8,
      # During conflict, the leadership trait may focus on resolution, but stress could lower efficiency.
      conflict: 0.7
    },
    team_dynamics: %{
      # A unified team enhances a leader's ability to inspire and direct.
      cohesive: 1.3,
      # The presence of varied dynamics results in standard leadership performance.
      mixed: 1.0,
      # Disorganized teams challenge leadership, often requiring more effort to stabilize.
      chaotic: 0.6
    },
    decision_complexity: %{
      # Simple decisions allow leaders to shine by implementing quick solutions.
      simple: 1.1,
      # Baseline complexity maintains regular leadership engagement.
      moderate: 1.0,
      # Complex decisions test leadership, requiring deeper analysis and strategy.
      complex: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :leadership,
    base_strength: 75,
    description: """
    Leadership is characterized by the ability to guide, inspire, and influence others toward achieving common goals. 
    It involves decision-making, strategic thinking, and the capacity to motivate and manage teams effectively.
    This trait influences how individuals approach challenges, communicate visions, and resolve conflicts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Communicative.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Social.Passivity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Communicative.Reticence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :team_motivation,
      :conflict_resolution,
      :vision_communication,
      :strategic_planning
    ],
    prompt_instructions: """
    Express leadership through clear directives and motivational language.

    Specifically:
    - Maintain a confident and assertive tone
    - Use compelling and visionary language
    - Frame challenges as opportunities for growth
    - Express emotional stability and calmness
    - Approach interactions with inclusivity and collaboration in mind
    """,
    state: [
      decision_making: 0.8,
      team_motivation: 0.75,
      conflict_resolution: 0.7,
      vision_communication: 0.85,
      strategic_planning: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_project}) do
    # A successful project enhances leadership qualities, particularly in motivation and decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        team_motivation: min(1.0, state.team_motivation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_conflict}) do
    # Team conflicts can test leadership, potentially reducing motivation and resolution abilities.
    %__MODULE__{
      state
      | team_motivation: max(0.3, state.team_motivation - 0.2),
        conflict_resolution: max(0.4, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :strategic_challenge}) do
    # Strategic challenges might increase strategic planning but can stress decision-making.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        decision_making: max(0.4, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :vision_achievement}) do
    # Achieving a vision significantly boosts communication and motivation aspects.
    %__MODULE__{
      state
      | vision_communication: min(1.0, state.vision_communication + 0.2),
        team_motivation: min(1.0, state.team_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    _team_motivation = Map.get(state, :team_motivation, 0.6)

    """
    Showcase leadership by presenting clear, strategic guidance.

    Specifically:
    - Use decisive language to outline plans and actions
    - Highlight strategic priorities with confidence
    - Encourage team collaboration with inclusive language
    - Maintain a calm and composed demeanor
    - Inspire with a forward-looking vision
    """
  end
end

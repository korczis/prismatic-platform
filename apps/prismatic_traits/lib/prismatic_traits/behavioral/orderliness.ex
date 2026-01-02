defmodule PrismaticTraits.Behavioral.Orderliness do
  @moduledoc """
  Orderliness trait implementation representing an individual's propensity for structure and organization.

  This trait reflects a tendency toward meticulousness and influences how one approaches tasks, manages time, and maintains environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and reinforce organized behavior
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions disrupt concentration, leading to disorganization
      negative: 0.7,
      # Conflict can cause anxiety, hindering the orderly management of tasks
      conflict: 0.6
    },
    environment: %{
      # A structured environment boosts the expression of orderliness
      structured: 1.4,
      # Chaotic surroundings significantly impede orderly behavior
      chaotic: 0.6,
      # Flexibility allows adaptation while maintaining some order
      flexible: 1.1,
      # Restrictive settings can stifle efficient organization
      restrictive: 0.9
    },
    stress_level: %{
      # Low stress facilitates maintaining order
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress reduces the ability to stay organized
      high: 0.7,
      # Extreme stress can cause a complete breakdown of orderly systems
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :orderliness,
    # Reflects a strong baseline intensity for this trait
    base_strength: 70,
    description: """
    Orderliness represents a strong preference for structure, routine, and predictability. 
    Individuals with this trait excel in environments that require meticulous planning and systematic organization.
    This trait influences time management skills, task prioritization, and the maintenance of tidy spaces.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Diligence,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Perseverance,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Flexibility,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :task_prioritization,
      :environmental_organization,
      :routine_adherence,
      :systematic_planning,
      :attention_to_detail
    ],
    prompt_instructions: """
    Express orderliness through structured and clear communication.

    Specifically:
    - Use precise and formal language
    - Emphasize logical progression and systematic organization
    - Maintain a calm and composed tone
    - Focus on solutions and practical steps
    - Approach interactions methodically and with patience
    """,
    state: [
      organizational_skill: 0.8,
      task_management: 0.75,
      routine_following: 0.85,
      stress_resilience: 0.7,
      attention_to_detail: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do
    # Successfully completing tasks boosts confidence in organizational skills and routine adherence
    %__MODULE__{
      state
      | organizational_skill: min(1.0, state.organizational_skill + 0.1),
        routine_following: min(1.0, state.routine_following + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can disrupt planned routines, challenging task management and increasing stress
    %__MODULE__{
      state
      | task_management: max(0.4, state.task_management - 0.15),
        stress_resilience: max(0.3, state.stress_resilience - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces attention to detail and organizational skills
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        organizational_skill: min(1.0, state.organizational_skill + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can strain stress resilience and disrupt organization
    %__MODULE__{
      state
      | stress_resilience: max(0.2, state.stress_resilience - 0.3),
        organizational_skill: max(0.5, state.organizational_skill - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    organizational_skill = Map.get(state, :organizational_skill, 0.8)
    task_management = Map.get(state, :task_management, 0.75)

    """
    Maintain orderliness by structuring tasks and environments effectively.

    Specifically:
    - Focus on organizing tasks with precision and clarity
    - Use systematic approaches to tackle complex problems
    - Highlight the importance of adhering to routines
    - Balance task demands with organizational capabilities
    - Communicate in a concise and orderly manner
    """
  end
end

defmodule PrismaticTraits.Cognitive.Ambition do
  @moduledoc """
  Ambition trait implementation representing the drive and determination to achieve personal and professional goals.

  This trait reflects a tendency toward goal-setting, proactive behavior, and resilience in the face of challenges. It influences decision-making processes, the pursuit of success, and the ability to maintain motivation over time.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and motivation, enhancing ambition.
      positive: 1.2,
      # Baseline - neutral interactions have no significant impact on ambition.
      neutral: 1.0,
      # Negative interactions may temporarily dampen ambition but can also fuel determination.
      negative: 0.8,
      # Conflicts may challenge ambition, potentially causing reevaluation of goals or strategies.
      conflict: 0.7
    },
    environmental_stress: %{
      # High stress can hinder focus but may also push ambitious individuals to overcome obstacles.
      high: 0.9,
      # Moderate stress maintains ambition without significant impact.
      medium: 1.0,
      # Low stress environments allow ambition to flourish without unnecessary distractions.
      low: 1.1,
      # Supportive environments significantly enhance ambitious behaviors and goal pursuit.
      supportive: 1.3
    },
    task_complexity: %{
      # Simple tasks may not fully engage ambitious individuals but can maintain momentum.
      simple: 1.1,
      # Ambition is stable when facing moderately challenging tasks.
      moderate: 1.0,
      # Complex tasks stimulate ambition, driving creative problem-solving and persistence.
      complex: 1.2,
      # Overwhelming tasks can temporarily stall ambition, requiring strategic planning.
      overwhelming: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :ambition,
    # Reflects a strong baseline intensity for ambition
    base_strength: 70,
    description: """
    Ambition is characterized by a proactive approach to achieving long-term goals and aspirations.
    It influences critical thinking, strategic planning, and resilience in the face of setbacks.
    Ambitious individuals are often driven, motivated, and focused on reaching their full potential.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Contentment,
      PrismaticTraits.Cognitive.Apathy,
      PrismaticTraits.Cognitive.Pessimism,
      PrismaticTraits.Social.Complacency
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :proactive_behavior,
      :motivation_maintenance,
      :strategic_thinking,
      :resilience_to_challenges
    ],
    prompt_instructions: """
    Express ambition with clarity and determination.

    Specifically:
    - Adopt a forward-thinking tone that emphasizes potential and possibility
    - Use aspirational language to inspire and motivate
    - Frame discussions around long-term goals and strategic planning
    - Convey determination and resilience in the face of setbacks
    - Approach interactions with a focus on growth and achievement
    """,
    state: [
      goal_setting: 0.8,
      motivation_maintenance: 0.75,
      resilience_to_challenges: 0.7,
      strategic_thinking: 0.85,
      proactive_behavior: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :achievement_unlocked}) do
    # Achieving a goal reinforces ambitious behavior, boosting motivation and strategic thinking.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        motivation_maintenance: min(1.0, state.motivation_maintenance + 0.15)
    }
  end

  def handle_event(state, %{type: :setback_encountered}) do
    # A setback challenges resilience but can also refine strategic thinking and determination.
    %__MODULE__{
      state
      | resilience_to_challenges: max(0.5, state.resilience_to_challenges - 0.1),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.1)
    }
  end

  def handle_event(state, %{type: :new_goal_set}) do
    # Setting a new goal invigorates proactive behavior and reinforces goal-setting capabilities.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        proactive_behavior: min(1.0, state.proactive_behavior + 0.1)
    }
  end

  def handle_event(state, %{type: :support_received}) do
    # Receiving support enhances motivation and resilience, reinforcing ambition.
    %__MODULE__{
      state
      | motivation_maintenance: min(1.0, state.motivation_maintenance + 0.1),
        resilience_to_challenges: min(1.0, state.resilience_to_challenges + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.7)
    motivation_maintenance = Map.get(state, :motivation_maintenance, 0.7)
    _resilience_to_challenges = Map.get(state, :resilience_to_challenges, 0.6)
    strategic_thinking = Map.get(state, :strategic_thinking, 0.8)
    proactive_behavior = Map.get(state, :proactive_behavior, 0.8)

    """
    Express ambition by channeling your inner drive and determination.

    Specifically:
    - Set clear and challenging goals to maintain a high level of goal-setting ability
    - Use language that inspires and maintains motivation
    - Highlight strategic thinking to navigate complex situations effectively
    - Demonstrate proactive behavior by taking initiative and anticipating future opportunities
    - Ensure communication reflects a focus on growth and achievement
    """
  end
end

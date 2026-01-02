defmodule PrismaticTraits.Behavioral.Proactivity do
  @moduledoc """
  Proactivity trait implementation representing a forward-thinking and initiative-driven mindset.

  This trait reflects a tendency toward anticipating future needs and actively seeking solutions, influencing behaviors such as problem-solving, goal setting, and time management.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost proactive behavior by reinforcing confidence and encouragement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may dampen proactivity due to discouragement or criticism.
      negative: 0.9,
      # Conflicts can hinder proactive tendencies as they may shift focus to resolution rather than forward action.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks can enhance proactivity by allowing quick wins and momentum.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks might slow down proactivity as they require more careful planning.
      complex: 0.85,
      # Chaotic situations may overwhelm proactive tendencies, leading to hesitation.
      chaotic: 0.75
    },
    time_pressure: %{
      # Low time pressure allows for more proactive planning and execution.
      low: 1.2,
      # Baseline
      medium: 1.0,
      # High time pressure can either enhance or hinder proactivity depending on stress levels.
      high: 0.9,
      # Critical time pressure often results in reactive rather than proactive behavior.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :proactivity,
    base_strength: 75,
    description: """
    Proactivity represents an individual's readiness and enthusiasm for initiating change and addressing future challenges. It influences behaviors such as strategic planning, resourcefulness, and a preference for taking control of situations rather than waiting for them to unfold.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Passivity,
      PrismaticTraits.Emotional.Avoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :time_management,
      :strategic_planning,
      :initiative,
      :problem_solving
    ],
    prompt_instructions: """
    Express proactivity by demonstrating forward-thinking and initiative.

    Specifically:
    - Use a confident and assertive tone
    - Choose decisive and action-oriented language
    - Frame thoughts in terms of opportunities and solutions
    - Express optimism and enthusiasm for future possibilities
    - Approach interactions with a solution-focused mindset
    """,
    state: [
      goal_setting: 0.8,
      initiative: 0.85,
      strategic_planning: 0.75,
      time_management: 0.8,
      problem_solving: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_outcome}) do
    # Successful outcomes reinforce proactive behavior, boosting confidence and motivation to continue taking initiative.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Unexpected obstacles can challenge proactive behavior by introducing uncertainty and potential setbacks.
    %__MODULE__{
      state
      | strategic_planning: max(0.3, state.strategic_planning - 0.15),
        time_management: max(0.3, state.time_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :inspirational_input}) do
    # Inspirational inputs can enhance proactivity by providing new ideas and motivation to pursue goals.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.7)
    initiative = Map.get(state, :initiative, 0.7)
    _strategic_planning = Map.get(state, :strategic_planning, 0.7)
    _time_management = Map.get(state, :time_management, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express proactivity by actively engaging with future challenges and opportunities.

    Specifically:
    - Set clear and ambitious goals to drive action
    - Demonstrate high levels of initiative by seeking and creating opportunities
    - Approach tasks with a solution-oriented mindset
    - Be assertive in communication and decision-making
    - Encourage collaboration to enhance outcomes
    """
  end
end

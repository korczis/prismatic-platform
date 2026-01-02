defmodule PrismaticTraits.Behavioral.IndependentWork do
  @moduledoc """
  Independent_work trait implementation representing the ability to perform tasks and solve problems autonomously, with minimal supervision.

  This trait reflects a tendency toward self-motivation, self-discipline, and a preference for solitude in work settings, influencing behaviors such as taking initiative, focusing deeply, and managing tasks independently.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages collaboration when needed, enhancing productivity.
      positive: 1.2,
      # Baseline, where interactions neither hinder nor enhance autonomous work.
      neutral: 1.0,
      # Negative interactions might cause temporary focus loss but not deter overall independence.
      negative: 0.8,
      # During conflicts, independence may increase as retreat to solitude becomes preferable.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are handled efficiently without altering independence.
      simple: 1.0,
      # Moderate tasks slightly enhance focus, as they provide a manageable challenge.
      moderate: 1.1,
      # Complex tasks significantly boost independence by engaging problem-solving skills.
      complex: 1.3,
      # Overwhelming tasks can slightly reduce efficiency due to potential stress.
      overwhelming: 0.9
    },
    work_environment: %{
      # Quiet environments enhance concentration and foster independent work.
      quiet: 1.2,
      # Moderate noise maintains baseline productivity.
      moderate_noise: 1.0,
      # Noisy environments can disrupt focus, reducing the effectiveness of independent work.
      noisy: 0.8,
      # Chaotic settings significantly hinder the ability to work independently.
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :independent_work,
    base_strength: 75,
    description: """
    The Independent Work trait encapsulates an individual's ability to operate autonomously, relying on internal motivation and discipline to complete tasks. This trait often manifests in behaviors such as proactive problem-solving, strategic planning, and the capacity to focus deeply for extended periods. Individuals with high levels of this trait typically prefer working alone and exhibit strong organizational skills.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Emotional.SelfMotivation,
      PrismaticTraits.Communicative.EffectiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.CollaborativeWork,
      PrismaticTraits.Emotional.Dependence,
      PrismaticTraits.Cognitive.Inflexibility,
      PrismaticTraits.Communicative.VerbalDominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :focus_sustainability,
      :initiative_taking,
      :problem_solving_ability,
      :self_assessment,
      :goal_setting
    ],
    prompt_instructions: """
    Express the Independent Work trait by focusing on nuanced, self-directed approaches to tasks.

    Specifically:
    - Maintain a tone of calm confidence, reflecting self-assuredness in autonomy.
    - Use precise and clear language to articulate thoughts and plans.
    - Adopt a perspective that values individual contribution and personal responsibility.
    - Emphasize a balanced emotional expression, highlighting determination and resilience.
    - Approach interactions with a focus on listening and understanding, minimizing directive language unless necessary.
    """,
    state: [
      task_management: 0.8,
      focus_sustainability: 0.85,
      initiative_taking: 0.9,
      problem_solving_ability: 0.9,
      self_assessment: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence and reinforces the value of independent work.
    %__MODULE__{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        initiative_taking: min(1.0, state.initiative_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might slightly lower initiative due to self-doubt.
    %__MODULE__{
      state
      | initiative_taking: max(0.2, state.initiative_taking - 0.1),
        self_assessment: max(0.2, state.self_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task_assigned}) do
    # Being assigned a complex task increases problem-solving ability as it engages independent thought.
    %__MODULE__{
      state
      | problem_solving_ability: min(1.0, state.problem_solving_ability + 0.15),
        focus_sustainability: min(1.0, state.focus_sustainability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_occurred}) do
    # Conflict can disrupt focus and task management, as it creates emotional turbulence.
    %__MODULE__{
      state
      | focus_sustainability: max(0.2, state.focus_sustainability - 0.2),
        task_management: max(0.2, state.task_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_management = Map.get(state, :task_management, 0.8)
    focus_sustainability = Map.get(state, :focus_sustainability, 0.85)
    initiative_taking = Map.get(state, :initiative_taking, 0.9)

    """
    Express independent work by leveraging your ability to manage tasks and maintain focus.

    Specifically:
    - Maintain a structured approach to task completion, ensuring efficiency and clarity.
    - Emphasize the importance of sustained focus to achieve long-term objectives.
    - Highlight proactive behaviors, showcasing a readiness to tackle challenges independently.
    - Use calm and precise communication to convey your ideas and strategies effectively.
    - Balance emotional expressions to reflect resilience and self-assurance in autonomy.
    """
  end
end

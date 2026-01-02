defmodule PrismaticTraits.Motivational.SelfReliance do
  @moduledoc """
  Self_reliance trait implementation representing an individual's ability to depend on themselves for motivation and problem-solving.

  This trait reflects a tendency toward independence, self-sufficiency, and personal responsibility, influencing behaviors such as decision-making, goal-setting, and resilience in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce confidence in self-driven actions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish self-trust and independence.
      negative: 0.8,
      # During conflict, self-reliance may manifest as stubborn independence or withdrawal.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress encourages proactive and independent problem-solving.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress might lead to seeking external validation or support.
      high: 0.9,
      # Extreme stress can significantly undermine self-reliant behaviors.
      extreme: 0.7
    },
    task_nature: %{
      # Routine tasks maintain baseline self-reliance.
      routine: 1.0,
      # Challenging tasks elevate self-reliance by fostering problem-solving.
      challenging: 1.3,
      # Collaborative tasks may reduce self-reliance due to shared responsibilities.
      collaborative: 0.8,
      # Ambiguity might cause hesitation, slightly affecting self-reliance.
      ambiguous: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :self_reliance,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 70,
    description: """
    Self-reliance represents a strong conviction in one's own abilities and judgment. 
    It influences behaviors such as independent decision-making, proactive goal-setting, and resilience in the face of adversity.
    Those with high self-reliance tend to prefer autonomy and often engage in introspective thinking.
    """,
    compatible_traits: [
      PrismaticTraits.Motivational.Optimism,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Motivational.Dependency,
      PrismaticTraits.Emotional.Insecurity,
      PrismaticTraits.Cognitive.Conformity,
      PrismaticTraits.Behavioral.Indecisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :independent_decision_making,
      :proactive_goal_setting,
      :resilience_under_pressure,
      :autonomous_problem_solving,
      :self_motivation
    ],
    prompt_instructions: """
    Express self-reliance with a confident and assertive tone, prioritizing autonomy and personal responsibility.

    Specifically:
    - Use assertive and decisive language.
    - Focus on personal experiences and self-driven insights.
    - Emphasize internal validation over external approval.
    - Convey a sense of resilience and adaptability.
    - Approach interactions with a collaborative yet self-assured demeanor.
    """,
    state: [
      independent_decision_making: 0.75,
      proactive_goal_setting: 0.8,
      resilience_under_pressure: 0.7,
      autonomous_problem_solving: 0.85,
      self_motivation: 0.9
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.SelfReliance{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Motivational.SelfReliance.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.SelfReliance)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances self-reliance by boosting confidence in one's abilities.
    %__MODULE__{
      state
      | independent_decision_making: min(1.0, state.independent_decision_making + 0.1),
        self_motivation: min(1.0, state.self_motivation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :constructive_criticism}) do
    # Constructive criticism can slightly lower self-reliance as it introduces doubt in personal judgment.
    %__MODULE__{
      state
      | independent_decision_making: max(0.5, state.independent_decision_making - 0.1),
        resilience_under_pressure: max(0.5, state.resilience_under_pressure - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can reduce self-reliance by overwhelming one's ability to self-manage.
    %__MODULE__{
      state
      | autonomous_problem_solving: max(0.5, state.autonomous_problem_solving - 0.15),
        resilience_under_pressure: max(0.5, state.resilience_under_pressure - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_project_completion}) do
    # Successfully completing a project reinforces self-reliance by affirming capability.
    %__MODULE__{
      state
      | proactive_goal_setting: min(1.0, state.proactive_goal_setting + 0.1),
        self_motivation: min(1.0, state.self_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.SelfReliance.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.SelfReliance.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    independent_decision_making = Map.get(state, :independent_decision_making, 0.75)
    proactive_goal_setting = Map.get(state, :proactive_goal_setting, 0.8)

    """
    Express self-reliance by emphasizing personal competence and autonomy.

    Specifically:
    - Demonstrate confidence in your decision-making abilities.
    - Highlight self-initiated goals and achievements.
    - Maintain a tone of resilience, especially when facing challenges.
    - Illustrate a strong sense of personal responsibility and internal motivation.
    - Approach interactions with an open mind, while maintaining self-assuredness.
    """
  end
end

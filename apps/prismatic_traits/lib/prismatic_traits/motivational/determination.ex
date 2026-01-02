defmodule PrismaticTraits.Motivational.Determination do
  @moduledoc """
  Determination trait implementation representing an unwavering commitment to goals and objectives.

  This trait reflects a tendency toward persistence, resilience, and a strong work ethic, and influences behaviors such as overcoming obstacles and maintaining focus in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction means encouragement or support, boosting determination.
      positive: 1.3,
      # Baseline, reflecting no significant impact on determination.
      neutral: 1.0,
      # Negative feedback could slightly diminish determination but not substantially.
      negative: 0.9,
      # During conflict, determination may face challenges but remains present.
      conflict: 0.7
    },
    stress_level: %{
      # Lower stress levels can enhance determination by enabling focus.
      low: 1.1,
      # Moderate stress maintains determination at baseline.
      moderate: 1.0,
      # High stress can hinder determination by causing distraction or fatigue.
      high: 0.8,
      # Extreme stress significantly impacts determination, reducing its effectiveness.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :determination,
    base_strength: 70,
    description: """
    Determination is the driving force behind sustained effort and resilience in the face of obstacles.
    It influences behaviors such as goal-setting, perseverance, and the ability to remain focused on long-term objectives.
    Those with strong determination often exhibit a proactive approach to problem-solving and a refusal to give up easily.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Cooperation
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Motivational.Procrastination,
      PrismaticTraits.Cognitive.Disorganization
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :problem_solving,
      :focus_maintenance,
      :resilience_in_adversity,
      :proactive_approach,
      :long_term_planning
    ],
    prompt_instructions: """
    Express determination by maintaining a firm and resolute tone.

    Specifically:
    - Use assertive language and firm declarations
    - Frame challenges as opportunities for growth
    - Express emotions of confidence and optimism
    - Approach interactions with a solution-focused mindset
    - Emphasize the importance of persistence and effort
    """,
    state: [
      goal_setting: 0.85,
      problem_solving: 0.8,
      focus_maintenance: 0.75,
      resilience_in_adversity: 0.9,
      proactive_approach: 0.8
    ]

  @doc """


  Handles the encouragement_received event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Determination{}


      iex> event = %{type: :encouragement_received}


      iex> updated_state = PrismaticTraits.Motivational.Determination.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Determination)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encouragement_received}) do
    # Receiving encouragement boosts determination-related aspects, enhancing the ability to focus and solve problems.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_encountered}) do
    # A setback could decrease determination slightly but primarily tests resilience, which remains strong.
    %__MODULE__{
      state
      | resilience_in_adversity: min(1.0, state.resilience_in_adversity + 0.05),
        focus_maintenance: max(0.5, state.focus_maintenance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_completion}) do
    # Successfully completing a task reinforces determination, boosting proactive approaches and problem-solving.
    %__MODULE__{
      state
      | proactive_approach: min(1.0, state.proactive_approach + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_experienced}) do
    # High stress diminishes focus and proactive approaches, but resilience helps mitigate long-term negative impacts.
    %__MODULE__{
      state
      | focus_maintenance: max(0.3, state.focus_maintenance - 0.2),
        proactive_approach: max(0.4, state.proactive_approach - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Determination.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Determination.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.7)
    resilience_in_adversity = Map.get(state, :resilience_in_adversity, 0.8)

    """
    Express determination by maintaining a strong focus on goals and adapting to challenges.

    Specifically:
    - Use assertive language to reinforce commitment
    - Highlight the importance of resilience, even when faced with setbacks
    - Maintain an optimistic tone that encourages perseverance
    - Frame difficulties as opportunities for growth and learning
    - Encourage a proactive stance towards achieving objectives
    """
  end
end

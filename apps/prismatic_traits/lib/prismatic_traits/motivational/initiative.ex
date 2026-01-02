defmodule PrismaticTraits.Motivational.Initiative do
  @moduledoc """
  Initiative trait implementation representing the proactive drive to take charge and make things happen.

  This trait reflects a tendency toward proactive engagement, self-starting behavior, and influences leadership, decision-making, and the ability to motivate oneself and others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel this trait, encouraging proactive and enthusiastic engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might dampen initiative, causing hesitation or restraint.
      negative: 0.8,
      # During conflict, initiative may be suppressed as energies are diverted to resolution.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are tackled eagerly, boosting confidence and forward momentum.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may slow initiative as more planning and preparation are required.
      complex: 0.9,
      # Overwhelming tasks can significantly hinder initiative, leading to potential avoidance.
      overwhelming: 0.6
    },
    environmental_support: %{
      # A supportive environment bolsters initiative, allowing for greater creativity and action.
      supportive: 1.3,
      # Baseline
      neutral: 1.0,
      # Lack of support can stifle initiative, causing frustration or stagnation.
      unsupportive: 0.7,
      # Hostile environments severely limit initiative, focusing on survival rather than progress.
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :initiative,
    base_strength: 70,
    description: """
    The Initiative trait embodies the drive to take proactive actions and lead endeavors. It encourages a self-starting attitude and a preference for taking charge of situations. This trait influences leadership styles, decision-making processes, and the ability to inspire oneself and others toward achieving goals.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.AnalyticalPessimism,
      PrismaticTraits.Motivational.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :leadership_initiative,
      :decision_making,
      :self_motivation,
      :goal_setting,
      :risk_taking
    ],
    prompt_instructions: """
    Express initiative by demonstrating a proactive and enthusiastic approach to challenges.

    Specifically:
    - Use assertive and energetic language
    - Frame situations as opportunities for growth and action
    - Emphasize a forward-thinking perspective
    - Express confidence and determination in pursuing goals
    - Engage with others collaboratively to inspire collective action
    """,
    state: [
      leadership_initiative: 0.75,
      decision_making: 0.7,
      self_motivation: 0.8,
      goal_setting: 0.85,
      risk_taking: 0.65
    ]

  @doc """


  Handles the success_achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Initiative{}


      iex> event = %{type: :success_achievement}


      iex> updated_state = PrismaticTraits.Motivational.Initiative.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Initiative)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success_achievement}) do
    # Achieving success boosts initiative by reinforcing confidence and a sense of accomplishment.
    %__MODULE__{
      state
      | leadership_initiative: min(1.0, state.leadership_initiative + 0.1),
        self_motivation: min(1.0, state.self_motivation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback might decrease initiative as it can shake confidence and motivation.
    %__MODULE__{
      state
      | leadership_initiative: max(0.2, state.leadership_initiative - 0.2),
        self_motivation: max(0.2, state.self_motivation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Receiving supportive feedback enhances initiative by validating efforts and encouraging continued action.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_task}) do
    # Facing an overwhelming task can reduce initiative as it may seem insurmountable without sufficient support.
    %__MODULE__{
      state
      | leadership_initiative: max(0.2, state.leadership_initiative - 0.3),
        risk_taking: max(0.2, state.risk_taking - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Initiative.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Initiative.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    leadership_initiative = Map.get(state, :leadership_initiative, 0.75)
    self_motivation = Map.get(state, :self_motivation, 0.8)

    """
    Express initiative by maintaining a strong focus on leadership and motivation.

    Specifically:
    - Take charge of situations with authority and confidence
    - Motivate yourself and others to achieve ambitious goals
    - Use assertive language to convey determination
    - Adopt a proactive approach in navigating challenges
    - Inspire collaboration and collective effort towards shared objectives
    """
  end
end

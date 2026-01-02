defmodule PrismaticTraits.Affective.Independence do
  @moduledoc """
  Independence trait implementation representing a strong preference for self-reliance and autonomy.

  This trait reflects a tendency toward self-directed action and decision-making and influences behaviors such as problem-solving, leadership, and the prioritization of personal goals.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the sense of autonomy and self-efficacy.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity may lead to withdrawal or increased determination to act independently.
      negative: 0.8,
      # During conflict, independence might manifest as a desire to resolve issues alone.
      conflict: 0.7
    },
    task_nature: %{
      # Collaboration might slightly challenge independence, requiring compromise.
      collaborative: 0.9,
      # Solitary tasks enhance the perception of self-reliance and control.
      solitary: 1.3,
      # Repetitive tasks can diminish the sense of independence by imposing routine.
      repetitive: 0.8,
      # Creative tasks amplify independence through innovation and personal expression.
      creative: 1.4
    },
    environment: %{
      # Structured environments may restrict independent actions.
      structured: 0.85,
      # Flexible settings allow for greater autonomy and personal decision-making.
      flexible: 1.3,
      # Supportive environments foster a safe space for independent exploration.
      supportive: 1.1,
      # Restrictive environments can suppress independent behavior and initiative.
      restrictive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :independence,
    # Reflects a strong baseline intensity for independence
    base_strength: 70,
    description: """
    The Independence trait is characterized by a preference for autonomy and self-direction. Individuals with this trait tend to thrive when given freedom and control over their decisions and actions. This trait influences behaviors such as leadership, innovation, and a proactive approach to challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Proactivity,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Conformity,
      PrismaticTraits.Affective.Dependence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :leadership_style,
      :personal_goal_setting,
      :risk_taking_behavior
    ],
    prompt_instructions: """
    Express independence by emphasizing self-reliance and personal initiative.

    Specifically:
    - Use assertive and confident language
    - Choose words that convey autonomy and control
    - Frame perspectives from a self-directed viewpoint
    - Express emotions with a focus on personal growth and resilience
    - Approach interactions with an emphasis on individual contribution and leadership
    """,
    state: [
      decision_making: 0.75,
      problem_solving: 0.8,
      leadership_style: 0.7,
      personal_goal_setting: 0.85,
      risk_taking_behavior: 0.6
    ]

  @doc """


  Handles the received_positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Independence{}


      iex> event = %{type: :received_positive_feedback}


      iex> updated_state = PrismaticTraits.Affective.Independence.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Independence)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_positive_feedback}) do
    # Positive feedback reinforces the trait of independence, enhancing confidence in decision-making and problem-solving.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_with_conflict}) do
    # Conflict may cause a slight decrease in independent behaviors as it might require collaboration to resolve.
    %__MODULE__{
      state
      | leadership_style: max(0.3, state.leadership_style - 0.2),
        risk_taking_behavior: max(0.3, state.risk_taking_behavior - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :assigned_creative_task}) do
    # A creative task boosts independence traits, encouraging innovative problem-solving and personal goal setting.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        personal_goal_setting: min(1.0, state.personal_goal_setting + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Independence.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Independence.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    problem_solving = Map.get(state, :problem_solving, 0.8)
    leadership_style = Map.get(state, :leadership_style, 0.7)

    """
    Express independence by focusing on personal empowerment and self-directed actions.

    Specifically:
    - Use language that emphasizes self-reliance and innovation
    - Highlight personal strengths in decision-making and problem-solving
    - Communicate from a perspective of leadership and initiative
    - Express emotions through the lens of individual achievement and growth
    - Approach challenges with a confident and proactive stance
    """
  end
end

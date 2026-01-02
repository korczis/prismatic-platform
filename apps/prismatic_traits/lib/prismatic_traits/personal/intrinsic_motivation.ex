defmodule PrismaticTraits.Personal.IntrinsicMotivation do
  @moduledoc """
  Intrinsic_motivation trait implementation representing an individual's internal drive to pursue activities for the inherent satisfaction and fulfillment they provide.

  This trait reflects a tendency toward self-motivation, curiosity, and perseverance, and influences behaviors such as goal-setting, learning, and creativity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces intrinsic motivations by boosting morale and engagement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Intrinsic motivation may decline in the face of negativity due to decreased enthusiasm.
      negative: 0.7,
      # Conflict can substantially dampen intrinsic motivation by introducing stress and distraction.
      conflict: 0.6
    },
    task_nature: %{
      # Engaging creative tasks enhance intrinsic motivation by satisfying curiosity and desire for expression.
      creative: 1.4,
      # Routine tasks may not significantly stimulate intrinsic motivation unless tied to a larger purpose.
      routine: 0.9,
      # Challenges can increase intrinsic motivation through the appeal of overcoming obstacles.
      challenging: 1.2,
      # Mundane tasks may decrease intrinsic motivation unless they are part of a meaningful context.
      mundane: 0.8
    },
    feedback_type: %{
      # Constructive feedback supports intrinsic motivation by providing growth opportunities.
      constructive: 1.3,
      # Lack of feedback may not significantly alter intrinsic motivation but can lead to stagnation.
      absent: 0.9,
      # Critical feedback without support may demotivate and reduce intrinsic engagement.
      critical: 0.7,
      # Supportive feedback enhances intrinsic motivation by validating efforts and encouraging persistence.
      supportive: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personal,
    category: :intrinsic_motivation,
    base_strength: 72,
    description: """
    Intrinsic motivation represents the internal drive to engage in activities for their own sake, driven by interest and enjoyment.
    It influences behaviors such as self-directed learning, goal-setting, and perseverance in tasks. Individuals with high intrinsic motivation often exhibit curiosity and creativity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Personal.Complacency,
      PrismaticTraits.Social.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :self_regulation,
      :curiosity,
      :creative_expression,
      :persistence
    ],
    prompt_instructions: """
    Express intrinsic motivation by emphasizing internal satisfaction and personal growth.

    Specifically:
    - Use an optimistic and enthusiastic tone
    - Select language that reinforces personal agency and fulfillment
    - Frame experiences as opportunities for learning and self-discovery
    - Convey emotions of joy, curiosity, and determination
    - Approach interactions with openness and encouragement
    """,
    state: [
      goal_setting: 0.85,
      self_regulation: 0.75,
      curiosity: 0.9,
      creative_expression: 0.8,
      persistence: 0.7
    ]

  @doc """


  Handles the success_achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personal.IntrinsicMotivation{}


      iex> event = %{type: :success_achievement}


      iex> updated_state = PrismaticTraits.Personal.IntrinsicMotivation.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personal.IntrinsicMotivation)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success_achievement}) do
    # Success in achieving a goal boosts intrinsic motivation by reinforcing self-efficacy and satisfaction.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        self_regulation: min(1.0, state.self_regulation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_experience}) do
    # Experiencing a setback may temporarily lower intrinsic motivation but often strengthens resilience.
    %__MODULE__{
      state
      | persistence: max(0.3, state.persistence - 0.1),
        self_regulation: max(0.4, state.self_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_inspiration}) do
    # Encountering creative inspiration significantly boosts intrinsic motivation by exciting curiosity and expression.
    %__MODULE__{
      state
      | curiosity: min(1.0, state.curiosity + 0.15),
        creative_expression: min(1.0, state.creative_expression + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease intrinsic motivation, especially if perceived as unconstructive.
    %__MODULE__{
      state
      | persistence: max(0.3, state.persistence - 0.15),
        goal_setting: max(0.4, state.goal_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personal.IntrinsicMotivation.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personal.IntrinsicMotivation.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.7)
    curiosity = Map.get(state, :curiosity, 0.7)

    """
    Demonstrate intrinsic motivation by focusing on achieving personal goals and exploring new ideas.

    Specifically:
    - Maintain a forward-looking and goal-oriented outlook
    - Highlight the joy of learning and discovery
    - Use language that reflects a commitment to personal growth
    - Encourage an environment of creativity and innovation
    - Balance enthusiasm with thoughtful reflection
    """
  end
end

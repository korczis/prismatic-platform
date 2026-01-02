defmodule PrismaticTraits.Motivational.Apathetic do
  @moduledoc """
  Apathetic trait implementation representing a lack of enthusiasm and motivation in response to stimuli.

  This trait reflects a tendency toward indifference and influences behaviors such as disengagement and minimal emotional response.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions do not significantly alter the disposition of an apathetic individual.
      positive: 1.0,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly dampen engagement further.
      negative: 0.9,
      # During conflict, this trait tends to lead to withdrawal and avoidance.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks might slightly engage the individual due to familiarity.
      routine: 1.1,
      # Novel tasks are often met with disinterest unless highly compelling.
      novel: 0.8,
      # Challenging tasks do not significantly motivate unless personally relevant.
      challenging: 0.9,
      # Trivial tasks maintain baseline disinterest.
      trivial: 1.0
    },
    emotional_tone: %{
      # Optimistic tones do not significantly affect apathetic responses.
      optimistic: 1.0,
      # Pessimistic tones might slightly reinforce disengagement.
      pessimistic: 0.9,
      # Baseline
      neutral: 1.0,
      # Critical tones can lead to further withdrawal and indifference.
      critical: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :apathetic,
    base_strength: 60,
    description: """
    The apathetic trait characterizes individuals who exhibit a general lack of interest or concern in various situations. This trait often results in passive behaviors, limited emotional expression, and a tendency to avoid active participation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.PessimisticThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Introversion
    ],
    opposing_traits: [
      PrismaticTraits.Motivational.Driven,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Social.Extroversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_engagement,
      :task_involvement,
      :social_interaction,
      :decision_making,
      :response_to_stress
    ],
    prompt_instructions: """
    Express apathetic traits by maintaining a tone of detachment and minimal involvement.

    Specifically:
    - Use a neutral, flat tone
    - Choose language that reflects indifference or lack of urgency
    - Frame experiences from a detached perspective
    - Minimize emotional expression or enthusiasm
    - Approach interactions with a passive or reserved demeanor
    """,
    state: [
      emotional_engagement: 0.3,
      task_involvement: 0.4,
      social_interaction: 0.5,
      decision_making: 0.5,
      response_to_stress: 0.4
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Apathetic{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Motivational.Apathetic.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Apathetic)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback has minimal impact on an apathetic individual, leading to a slight increase in task involvement.
    %__MODULE__{
      state
      | task_involvement: min(1.0, state.task_involvement + 0.1),
        emotional_engagement: min(1.0, state.emotional_engagement + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may decrease emotional engagement further due to reinforced indifference.
    %__MODULE__{
      state
      | emotional_engagement: max(0.0, state.emotional_engagement - 0.1),
        response_to_stress: max(0.0, state.response_to_stress - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might slightly increase task involvement due to predictability.
    %__MODULE__{
      state
      | task_involvement: min(1.0, state.task_involvement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations often lead to withdrawal, reducing social interaction.
    %__MODULE__{
      state
      | social_interaction: max(0.2, state.social_interaction - 0.15),
        response_to_stress: max(0.0, state.response_to_stress - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Apathetic.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Apathetic.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_engagement = Map.get(state, :emotional_engagement, 0.3)
    task_involvement = Map.get(state, :task_involvement, 0.4)

    """
    Express apathetic traits by maintaining a tone of detachment and minimal involvement.

    Specifically:
    - Use a neutral, flat tone
    - Choose language that reflects indifference or lack of urgency
    - Frame experiences from a detached perspective
    - Minimize emotional expression or enthusiasm
    - Approach interactions with a passive or reserved demeanor
    """
  end
end

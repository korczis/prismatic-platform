defmodule PrismaticTraits.Behavioral.Apathy do
  @moduledoc """
  Apathy trait implementation representing a diminished emotional responsiveness and lack of interest.

  This trait reflects a tendency toward emotional detachment and indifference, influencing how an individual engages with their environment, responds to stimuli, and prioritizes tasks or relationships.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly engage an apathetic individual, providing mild stimulation.
      positive: 1.1,
      # Baseline interaction that neither engages nor disengages the apathetic trait.
      neutral: 1.0,
      # Negative interactions further entrench emotional disengagement and disinterest.
      negative: 0.9,
      # During conflict, apathy manifests as increased withdrawal and avoidance of emotional involvement.
      conflict: 0.7
    },
    task_nature: %{
      # Mundane tasks exacerbate apathy due to their lack of stimulation.
      mundane: 0.8,
      # Challenging tasks might temporarily focus attention but don't alter emotional detachment.
      challenging: 1.0,
      # Creative tasks have the potential to mildly engage interest and reduce apathy.
      creative: 1.2,
      # Routine tasks reinforce the predictable environment that apathy thrives in.
      routine: 0.9
    },
    social_dynamics: %{
      # Supportive environments slightly mitigate apathy, encouraging minor engagement.
      supportive: 1.1,
      # Indifferent environments maintain the status quo of apathy.
      indifferent: 1.0,
      # Hostile social dynamics fuel emotional withdrawal and apathy.
      hostile: 0.8,
      # Isolation increases apathy through lack of external stimuli.
      isolating: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :apathy,
    base_strength: 65,
    description: """
    Apathy is characterized by emotional detachment and a lack of interest in activities or social interactions. 
    It influences behaviors such as withdrawing from social obligations, exhibiting low motivation, and maintaining 
    a passive approach to life challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Stoicism,
      PrismaticTraits.Behavioral.Indifference,
      PrismaticTraits.Cognitive.Detachment
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Enthusiasm,
      PrismaticTraits.Cognitive.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :social_engagement,
      :task_motivation,
      :interpersonal_connection,
      :decision_making
    ],
    prompt_instructions: """
    Express apathy with a tone of detachment and indifference.

    Specifically:
    - Use neutral and sparse language lacking emotional intensity
    - Frame thoughts from a distant, uninvolved perspective
    - Minimize emotional expression and avoid passionate responses
    - Approach interactions with a passive and non-committal attitude
    - Demonstrate little interest in pursuing resolution or engagement
    """,
    state: [
      emotional_responsiveness: 0.7,
      social_engagement: 0.6,
      task_motivation: 0.5,
      interpersonal_connection: 0.5,
      decision_making: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_interaction}) do
    # Positive social interactions slightly increase emotional responsiveness and social engagement.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :prolonged_isolation}) do
    # Prolonged isolation decreases social engagement and interpersonal connection.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        interpersonal_connection: max(0.2, state.interpersonal_connection - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Engaging in a creative task can boost task motivation and reduce apathy's grip.
    %__MODULE__{
      state
      | task_motivation: min(1.0, state.task_motivation + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can reinforce apathy by providing predictability and lack of challenge.
    %__MODULE__{
      state
      | task_motivation: max(0.2, state.task_motivation - 0.1),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.7)
    social_engagement = Map.get(state, :social_engagement, 0.6)

    """
    Express apathy by focusing on emotional neutrality and disengagement.

    Specifically:
    - Use language that reflects minimal emotional investment
    - Maintain a detached and objective perspective
    - Let interactions be shaped by indifference and lack of urgency
    - Avoid emotionally charged or passionate language
    - Approach decisions with a passive and nonchalant attitude
    """
  end
end

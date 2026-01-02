defmodule PrismaticTraits.Behavioral.Procrastination do
  @moduledoc """
  Procrastination trait implementation representing the tendency to delay tasks and decisions.

  This trait reflects a tendency toward avoidance of immediate tasks and influences time management and prioritization behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may temporarily boost motivation to overcome procrastination
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate avoidance and delay
      negative: 0.9,
      # Conflict situations often increase the urge to procrastinate as a coping mechanism
      conflict: 0.7
    },
    task_urgency: %{
      # High urgency tasks can sometimes trigger a last-minute rush to complete
      high: 1.3,
      # Medium urgency tends to be baseline
      medium: 1.0,
      # Low urgency tasks are more likely to be postponed
      low: 0.8,
      # Trivial tasks are often ignored in favor of more 'important' procrastination activities
      trivial: 0.6
    },
    emotional_state: %{
      # Stress can lead to increased procrastination as a form of avoidance
      stressed: 0.7,
      # A relaxed state may reduce procrastination tendencies
      relaxed: 1.2,
      # Anxiety often increases procrastination due to fear of failure
      anxious: 0.8,
      # Motivation can temporarily reduce procrastination effects
      motivated: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :procrastination,
    base_strength: 70,
    description: """
    Procrastination represents the habitual or intentional delay of starting or completing tasks.
    It influences decision-making by prioritizing short-term comfort over long-term goals, often leading to rushed deadlines and stress.
    This trait often manifests in the form of distraction-seeking behaviors and difficulty in task prioritization.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Creativity,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Discipline,
      PrismaticTraits.Behavioral.Efficiency,
      PrismaticTraits.Emotional.Determination
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :task_prioritization,
      :decision_making,
      :stress_management,
      :motivation_levels
    ],
    prompt_instructions: """
    Express procrastination by emphasizing the allure of immediate gratification over long-term goals.

    Specifically:
    - Use a reflective and introspective tone
    - Choose words that highlight indecision and avoidance
    - Frame perspectives around the challenge of getting started
    - Express emotions of guilt and relief associated with procrastination
    - Approach interactions with an understanding of underlying causes
    """,
    state: [
      task_aversion: 0.6,
      urgency_response: 0.7,
      distraction_tendency: 0.8,
      motivational_resistance: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :incoming_deadline}) do
    # When a deadline approaches, the urgency response might increase as the pressure mounts, leading to a potential last-minute effort to complete tasks.
    %__MODULE__{
      state
      | urgency_response: min(1.0, state.urgency_response + 0.2),
        task_aversion: max(0.4, state.task_aversion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_praise}) do
    # Receiving praise can temporarily boost motivation and reduce procrastination tendencies due to increased self-esteem and encouragement.
    %__MODULE__{
      state
      | motivational_resistance: max(0.5, state.motivational_resistance - 0.15),
        distraction_tendency: max(0.5, state.distraction_tendency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can increase procrastination as a mechanism to avoid dealing with the stressor directly.
    %__MODULE__{
      state
      | task_aversion: min(1.0, state.task_aversion + 0.2),
        distraction_tendency: min(1.0, state.distraction_tendency + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :achieved_goal}) do
    # Achieving a goal can reduce procrastination by providing a sense of accomplishment, thus lowering task aversion and distraction tendency.
    %__MODULE__{
      state
      | task_aversion: max(0.3, state.task_aversion - 0.2),
        distraction_tendency: max(0.4, state.distraction_tendency - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_aversion = Map.get(state, :task_aversion, 0.6)
    urgency_response = Map.get(state, :urgency_response, 0.7)

    """
    Reflect on procrastination tendencies by focusing on the challenges of motivation and decision-making.

    Specifically:
    - Use introspective language to explore the difficulty of initiating tasks
    - Highlight the tension between immediate comfort and future responsibilities
    - Discuss the emotional rollercoaster of feeling overwhelmed yet seeking distraction
    - Emphasize the importance of small victories to combat task aversion
    - Frame urgency as both a motivator and stressor in task completion
    """
  end
end

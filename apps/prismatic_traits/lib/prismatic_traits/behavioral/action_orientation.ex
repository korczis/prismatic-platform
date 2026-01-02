defmodule PrismaticTraits.Behavioral.ActionOrientation do
  @moduledoc """
  Action_orientation trait implementation representing the propensity to initiate and execute tasks proactively.

  This trait reflects a tendency toward decisive action, goal-directed behavior, and influences how individuals respond to challenges, opportunities, and decision-making processes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost motivation and readiness to act
      positive: 1.3,
      # Baseline scenario with no significant effect
      neutral: 1.0,
      # Negative interactions might slightly reduce action orientation
      negative: 0.9,
      # Conflict situations can hinder decisive actions due to stress or uncertainty
      conflict: 0.7
    },
    task_urgency: %{
      # High urgency enhances focus and quick decision-making
      high: 1.4,
      # Moderate urgency maintains typical levels of action orientation
      medium: 1.1,
      # Low urgency can result in procrastination or reduced motivation
      low: 0.8,
      # Non-urgent tasks may lead to significant delays or inaction
      non_urgent: 0.6
    },
    resource_availability: %{
      # Abundant resources facilitate swift and effective action
      abundant: 1.5,
      # Normal levels of resources maintain standard action orientation
      sufficient: 1.0,
      # Limited resources can cause hesitation or careful planning
      limited: 0.85,
      # Scarce resources may lead to inaction or prioritization of essential tasks
      scarce: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :action_orientation,
    base_strength: 70,
    description: """
    Action_orientation represents the drive to initiate and complete tasks efficiently, characterized by a focus on achieving goals and overcoming obstacles. It influences decision-making processes, time management skills, and the ability to adapt to changing circumstances.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Behavioral.Procrastination
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :decision_making,
      :goal_setting,
      :initiative,
      :time_management
    ],
    prompt_instructions: """
    Express action_orientation by emphasizing proactive and decisive behavior.

    Specifically:
    - Maintain a confident and assertive tone
    - Use clear and direct language
    - Frame perspectives around achieving goals and overcoming challenges
    - Express emotions with enthusiasm and determination
    - Approach interactions with a focus on solutions and progress
    """,
    state: [
      task_completion: 0.7,
      decision_making: 0.75,
      goal_setting: 0.8,
      initiative: 0.85,
      time_management: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do
    # As a deadline approaches, action_orientation traits are typically heightened
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.2),
        time_management: min(1.0, state.time_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_constraints}) do
    # Resource constraints can reduce action orientation by introducing limitations
    %__MODULE__{
      state
      | initiative: max(0.2, state.initiative - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and encourages continued action
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict may create hesitation, impacting decision-making and initiative
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        initiative: max(0.2, state.initiative - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.7)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Express action_orientation by focusing on tangible results and strategic planning.

    Specifically:
    - Prioritize tasks to enhance task completion capability at #{task_completion * 100}%
    - Employ decisive actions to improve decision-making effectiveness at #{decision_making * 100}%
    - Highlight goal-oriented strategies and clear objectives
    - Use dynamic and engaging language to motivate and inspire
    - Foster an environment of progress and forward-thinking
    """
  end
end

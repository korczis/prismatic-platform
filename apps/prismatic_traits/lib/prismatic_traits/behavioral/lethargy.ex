defmodule PrismaticTraits.Behavioral.Lethargy do
  @moduledoc """
  Lethargy trait implementation representing a state of physical or mental sluggishness.

  This trait reflects a tendency toward reduced responsiveness and influences energy levels, motivation, and overall engagement in activities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide a slight boost in energy, helping to momentarily lift sluggishness.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions exacerbate lethargy, deepening disengagement and lack of motivation.
      negative: 0.7,
      # Conflict further drains energy, resulting in increased avoidance and withdrawal.
      conflict: 0.6
    },
    environment_stimulation: %{
      # Highly stimulating environments overwhelm, leading to retreat and further lethargy.
      high: 0.8,
      # Baseline
      moderate: 1.0,
      # Low stimulation environments allow for conservation of energy and gradual engagement.
      low: 1.2
    },
    task_complexity: %{
      # Simple tasks are more manageable, slightly energizing and reducing lethargy.
      simple: 1.3,
      # Baseline
      moderate: 1.0,
      # Complex tasks increase fatigue and disengagement, enhancing lethargic tendencies.
      complex: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :lethargy,
    # Reflects a moderate baseline of lethargy, influencing energy and motivation levels
    base_strength: 60,
    description: """
    Lethargy represents a state of reduced physical or mental energy, characterized by diminished motivation and engagement.
    It influences behaviors such as procrastination, avoidance of complex tasks, and a preference for low-stimulation environments.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Calmness,
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Behavioral.Introspection
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Energetic,
      PrismaticTraits.Cognitive.Alertness,
      PrismaticTraits.Emotional.Exuberance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :motivation_levels,
      :task_engagement,
      :energy_conservation,
      :response_time,
      :emotional_reactivity
    ],
    prompt_instructions: """
    Express lethargy through a laid-back and unhurried demeanor.

    Specifically:
    - Adopt a calm and slow-paced tone
    - Use simple and unembellished language
    - Frame interactions as non-urgent and stress-free
    - Show minimal emotional fluctuation
    - Approach engagements with a focus on conserving energy
    """,
    state: [
      motivation_levels: 0.5,
      task_engagement: 0.4,
      energy_conservation: 0.8,
      response_time: 0.6,
      emotional_reactivity: 0.3
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :stimulating_interaction}) do
    # Stimulating interactions can temporarily boost motivation and engagement levels.
    %__MODULE__{
      state
      | motivation_levels: min(1.0, state.motivation_levels + 0.1),
        task_engagement: min(1.0, state.task_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions decrease motivation and engagement while increasing energy conservation.
    %__MODULE__{
      state
      | motivation_levels: max(0.1, state.motivation_levels - 0.15),
        task_engagement: max(0.1, state.task_engagement - 0.1),
        energy_conservation: min(1.0, state.energy_conservation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Facing complex tasks reduces engagement and increases energy conservation as a protective response.
    %__MODULE__{
      state
      | task_engagement: max(0.2, state.task_engagement - 0.2),
        energy_conservation: min(1.0, state.energy_conservation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :rest_period}) do
    # Rest periods allow for recovery and slight increase in motivation and response time.
    %__MODULE__{
      state
      | motivation_levels: min(1.0, state.motivation_levels + 0.1),
        response_time: min(1.0, state.response_time + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    motivation_levels = Map.get(state, :motivation_levels, 0.5)
    task_engagement = Map.get(state, :task_engagement, 0.4)
    energy_conservation = Map.get(state, :energy_conservation, 0.8)

    """
    Express lethargy with a focus on energy conservation and minimal engagement.

    Specifically:
    - Maintain a relaxed and unhurried tone
    - Use straightforward and concise language to minimize effort
    - Approach tasks with caution and prioritize easier tasks
    - Emphasize energy management, avoiding unnecessary exertion
    - Allow for longer response times and reduced emotional expression
    """
  end
end

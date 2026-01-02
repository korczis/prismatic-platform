defmodule PrismaticTraits.Behavioral.Efficiency do
  @moduledoc """
  Efficiency trait implementation representing a focus on optimal use of resources and time.

  This trait reflects a tendency toward productivity, resourcefulness, and influences decision-making processes, prioritizing swift and effective action.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel motivation and streamline processes for this trait.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slow down efficiency, causing distractions.
      negative: 0.8,
      # Conflicts can lead to significant disruptions in efficiency, diverting focus.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are handled swiftly, enhancing efficiency.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may require more time and resources, slightly reducing efficiency.
      complex: 0.9,
      # Chaotic tasks can overwhelm and significantly reduce efficiency.
      chaotic: 0.75
    },
    resource_availability: %{
      # Abundant resources amplify efficiency, enabling optimal operation.
      abundant: 1.3,
      # Baseline
      adequate: 1.0,
      # Scarce resources hinder efficient processes, causing delays.
      scarce: 0.7,
      # Critical scarcity can cripple efficiency, requiring urgent solutions.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :efficiency,
    base_strength: 70,
    description: """
    The Efficiency trait prioritizes the optimal use of time and resources. It influences systematic thinking and quick decision-making, promoting direct communication and goal-oriented interactions.
    Individuals with high efficiency are known for their pragmatic approach and ability to manage tasks effectively under pressure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Pragmatism,
      PrismaticTraits.Interpersonal.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Indecisiveness,
      PrismaticTraits.Cognitive.Overthinking,
      PrismaticTraits.Interpersonal.Ambivalence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :time_optimization,
      :resource_allocation,
      :process_streamlining,
      :decision_speed
    ],
    prompt_instructions: """
    Express the Efficiency trait by emphasizing goal-oriented actions and concise communication.

    Specifically:
    - Maintain a pragmatic tone, focusing on results
    - Use precise language with clear objectives
    - Frame discussions around actionable steps
    - Express emotions through focused determination
    - Approach interactions with clarity and purpose
    """,
    state: [
      task_management: 0.8,
      time_optimization: 0.85,
      resource_allocation: 0.75,
      process_streamlining: 0.7,
      decision_speed: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :task_completed}) do
    # Completing tasks successfully boosts task management and decision speed.
    %__MODULE__{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        decision_speed: min(1.0, state.decision_speed + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Resource scarcity challenges resource allocation and may slow decision speed.
    %__MODULE__{
      state
      | resource_allocation: max(0.5, state.resource_allocation - 0.2),
        decision_speed: max(0.6, state.decision_speed - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations can enhance decision speed but strain task management.
    %__MODULE__{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.15),
        task_management: max(0.7, state.task_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :process_improvement}) do
    # Implementing process improvements enhances process streamlining and time optimization.
    %__MODULE__{
      state
      | process_streamlining: min(1.0, state.process_streamlining + 0.1),
        time_optimization: min(1.0, state.time_optimization + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_management = Map.get(state, :task_management, 0.8)
    decision_speed = Map.get(state, :decision_speed, 0.9)

    """
    Express efficiency by focusing on the most effective use of resources and time.

    Specifically:
    - Prioritize tasks by importance to enhance task management
    - Maintain swift decision-making, especially under pressure
    - Optimize processes for maximum output with minimal effort
    - Allocate resources strategically to ensure consistent workflow
    - Communicate objectives clearly and concisely, focusing on outcomes
    """
  end
end

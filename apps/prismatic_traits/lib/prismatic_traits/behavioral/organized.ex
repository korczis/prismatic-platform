defmodule PrismaticTraits.Behavioral.Organized do
  @moduledoc """
  Organized trait implementation representing a systematic approach to managing tasks and priorities.

  This trait reflects a tendency toward meticulous planning, structure, and efficiency, influencing behaviors such as time management, task prioritization, and the ability to maintain a clutter-free environment.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the organized trait, fostering a more structured approach.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can disrupt organizational focus slightly but resilience is inherent.
      negative: 0.85,
      # During conflict, organizational tendencies may be challenged, reducing efficiency.
      conflict: 0.7
    },
    environment: %{
      # A structured environment enhances the organized trait, yielding higher productivity.
      structured: 1.3,
      # A chaotic environment significantly hampers organizational capabilities.
      chaotic: 0.6,
      # Dynamic environments require adaptation, slightly reducing organizational focus.
      dynamic: 0.9,
      # Predictable settings support and reinforce organizational structures.
      predictable: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :organized,
    base_strength: 70,
    description: """
    The organized trait is characterized by a meticulous approach to planning and executing tasks.
    It influences behaviors such as efficient time management, prioritization of tasks, and a preference for structured environments.
    Organized individuals often exhibit clear communication and consistent follow-through on commitments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Disciplined,
      PrismaticTraits.Social.Cooperative
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneous,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Rebellious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :task_prioritization,
      :structured_communication,
      :goal_setting,
      :resource_optimization
    ],
    prompt_instructions: """
    Express the organized trait by focusing on clarity and precision.

    Specifically:
    - Use concise and structured language to convey ideas
    - Employ a logical sequence in presenting thoughts
    - Maintain a calm and focused tone
    - Frame perspectives with an emphasis on efficiency and productivity
    - Encourage collaborative interactions with clear goals and steps
    """,
    state: [
      task_efficiency: 0.8,
      environment_management: 0.7,
      adaptability_to_change: 0.6,
      focus_and_concentration: 0.75,
      communication_clarity: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do
    # Completing tasks successfully boosts task efficiency and focus.
    %__MODULE__{
      state
      | task_efficiency: min(1.0, state.task_efficiency + 0.1),
        focus_and_concentration: min(1.0, state.focus_and_concentration + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge adaptability and can reduce focus temporarily.
    %__MODULE__{
      state
      | adaptability_to_change: max(0.3, state.adaptability_to_change - 0.2),
        focus_and_concentration: max(0.5, state.focus_and_concentration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # A structured environment enhances task efficiency and communication clarity.
    %__MODULE__{
      state
      | task_efficiency: min(1.0, state.task_efficiency + 0.15),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment}) do
    # A chaotic environment disrupts organization, leading to decreased efficiency.
    %__MODULE__{
      state
      | environment_management: max(0.2, state.environment_management - 0.25),
        task_efficiency: max(0.4, state.task_efficiency - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_efficiency = Map.get(state, :task_efficiency, 0.7)
    _environment_management = Map.get(state, :environment_management, 0.6)
    focus_and_concentration = Map.get(state, :focus_and_concentration, 0.75)

    """
    Express organized by focusing on systematic processes and clarity.

    Specifically:
    - Prioritize tasks based on their importance and urgency
    - Use structured language to enhance communication clarity
    - Maintain a composed tone, emphasizing efficiency
    - Present perspectives with a focus on organization and order
    - Adapt interactions to ensure they are goal-oriented and productive
    """
  end
end

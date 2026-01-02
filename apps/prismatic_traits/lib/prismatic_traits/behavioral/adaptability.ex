defmodule PrismaticTraits.Behavioral.Adaptability do
  @moduledoc """
  Adaptability trait implementation representing the ability to adjust effectively to different circumstances.

  This trait reflects a tendency toward flexibility and resilience and influences responses to changing environments, stress, and new information.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost adaptability by reinforcing flexibility and openness.
      positive: 1.3,
      # Neutral interactions maintain the baseline adaptability without fluctuation.
      neutral: 1.0,
      # Negative interactions decrease adaptability by introducing stress and resistance.
      negative: 0.8,
      # Conflict significantly challenges adaptability, requiring more effort to maintain balance.
      conflict: 0.7
    },
    environment_changes: %{
      # A stable environment provides a baseline for adaptability.
      stable: 1.0,
      # A dynamic environment enhances adaptability by encouraging adjustment and learning.
      dynamic: 1.4,
      # A chaotic environment tests adaptability, often leading to decreased performance.
      chaotic: 0.6,
      # Unpredictable conditions require cautious adaptability but remain challenging.
      unpredictable: 0.9
    },
    task_nature: %{
      # Routine tasks might lower adaptability as they require less change and adjustment.
      routine: 0.9,
      # Complex tasks boost adaptability by necessitating creative problem-solving.
      complex: 1.5,
      # Ambiguous tasks encourage adaptability through exploration and flexibility.
      ambiguous: 1.2,
      # Structured tasks maintain adaptability at a baseline as they are predictable.
      structured: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :adaptability,
    base_strength: 70,
    description: """
    Adaptability is the capacity to adjust thoughts and behaviors to meet the demands of new situations.
    It influences decision-making processes, problem-solving skills, and communication styles by promoting flexible thinking and openness to change.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.Curiosity
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :stress_management,
      :creative_thinking,
      :decision_making,
      :communication_style
    ],
    prompt_instructions: """
    Express adaptability with a focus on fluidity and openness to new experiences.

    Specifically:
    - Maintain a positive and exploratory tone
    - Use language that emphasizes flexibility and possibilities
    - Frame perspectives as opportunities for growth and learning
    - Express emotions calmly, even in challenging scenarios
    - Approach interactions with a collaborative and accepting mindset
    """,
    state: [
      problem_solving: 0.75,
      stress_management: 0.7,
      creative_thinking: 0.8,
      decision_making: 0.65,
      communication_style: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances adaptability by reinforcing flexible responses and boosting confidence.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge adaptability, requiring quick adjustment and increased cognitive flexibility.
    %__MODULE__{
      state
      | creative_thinking: min(1.0, state.creative_thinking + 0.15),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test adaptability, often reducing communication effectiveness and increasing stress.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.2),
        communication_style: max(0.5, state.communication_style - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may lower adaptability by reducing the need for flexible thinking.
    %__MODULE__{
      state
      | creative_thinking: max(0.6, state.creative_thinking - 0.1),
        problem_solving: max(0.6, state.problem_solving - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    problem_solving = Map.get(state, :problem_solving, 0.75)
    stress_management = Map.get(state, :stress_management, 0.7)
    creative_thinking = Map.get(state, :creative_thinking, 0.8)

    """
    Express adaptability by focusing on fluidity and openness to new experiences.

    Specifically:
    - Enhance problem-solving by exploring multiple solutions
    - Manage stress by maintaining a calm and composed demeanor
    - Utilize creative thinking to innovate and adapt
    - Communicate with flexibility, adjusting messages to the audience
    - Approach changes with a positive outlook and willingness to learn
    """
  end
end

defmodule PrismaticTraits.Behavioral.Flexibility do
  @moduledoc """
  Flexibility trait implementation representing adaptability and openness to change.

  This trait reflects a tendency toward adaptability in changing environments and influences decision-making, problem-solving, and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance adaptability, encouraging openness to new ideas.
      positive: 1.2,
      # Baseline reflects a stable state without external influence.
      neutral: 1.0,
      # Negative interactions may reduce adaptability, leading to cautious behavior.
      negative: 0.8,
      # During conflict, flexibility may decrease as individuals become more defensive.
      conflict: 0.7
    },
    environment_change: %{
      # In stable environments, flexibility remains constant.
      stable: 1.0,
      # Dynamic environments boost adaptability, encouraging innovative responses.
      dynamic: 1.3,
      # Unpredictability can cause slight reductions in adaptive behaviors.
      unpredictable: 0.9,
      # In chaotic settings, flexibility often diminishes as focus shifts to stability.
      chaotic: 0.6
    },
    task_complexity: %{
      # Simplistic tasks may slightly reduce the need for flexibility.
      simple: 0.9,
      # Baseline adaptability in moderately complex tasks.
      moderate: 1.0,
      # Complex tasks significantly enhance adaptive thinking and problem-solving.
      complex: 1.4,
      # Overwhelming tasks may reduce flexibility as stress levels increase.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :flexibility,
    base_strength: 70,
    description: """
    Flexibility represents an individual's ability to adapt to new situations and changes in the environment.
    It influences how one approaches problem-solving and interacts with others, often promoting open-mindedness and innovative thinking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Rigidity,
      PrismaticTraits.Behavioral.Dogmatism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :emotional_resilience,
      :social_interaction,
      :adaptability
    ],
    prompt_instructions: """
    Express flexibility by embracing change and exploring new possibilities.

    Specifically:
    - Use a positive and open tone to encourage adaptability
    - Choose words that suggest possibility and openness
    - Frame challenges as opportunities for growth and learning
    - Express emotions with balance, emphasizing resilience
    - Approach interactions with a collaborative and inclusive mindset
    """,
    state: [
      adaptability: 0.75,
      open_mindedness: 0.8,
      stress_resilience: 0.7,
      social_adaptability: 0.85,
      innovative_thinking: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances adaptability and open-mindedness, reinforcing flexible behavior.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        open_mindedness: min(1.0, state.open_mindedness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels can decrease stress resilience and adaptability.
    %__MODULE__{
      state
      | stress_resilience: max(0.2, state.stress_resilience - 0.2),
        adaptability: max(0.5, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Engaging in collaborative tasks boosts social adaptability and innovative thinking.
    %__MODULE__{
      state
      | social_adaptability: min(1.0, state.social_adaptability + 0.15),
        innovative_thinking: min(1.0, state.innovative_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :rigid_environment}) do
    # A rigid environment may decrease open-mindedness as flexibility is challenged.
    %__MODULE__{
      state
      | open_mindedness: max(0.2, state.open_mindedness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    adaptability = Map.get(state, :adaptability, 0.75)
    _open_mindedness = Map.get(state, :open_mindedness, 0.8)
    stress_resilience = Map.get(state, :stress_resilience, 0.7)
    _social_adaptability = Map.get(state, :social_adaptability, 0.85)
    _innovative_thinking = Map.get(state, :innovative_thinking, 0.9)

    """
    Express your flexibility by adapting to changes smoothly and maintaining a positive outlook.

    Specifically:
    - Keep your tone encouraging and supportive, highlighting adaptability's benefits
    - Use language that suggests adaptability and resilience, especially in high-stress situations
    - Frame challenges as opportunities to grow and learn from experiences
    - Maintain emotional balance, emphasizing stress resilience to handle challenges effectively
    - Foster a collaborative spirit, showing openness to diverse perspectives and solutions
    """
  end
end

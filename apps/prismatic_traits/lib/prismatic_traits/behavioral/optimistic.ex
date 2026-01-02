defmodule PrismaticTraits.Behavioral.Optimistic do
  @moduledoc """
  Optimistic trait implementation representing a hopeful and positive outlook on life.

  This trait reflects a tendency toward positive thinking and influences behaviors such as resilience, adaptability, and constructive engagement with challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the optimistic outlook, boosting confidence and motivation.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Optimism helps mitigate negativity, maintaining a slight but stable positive outlook.
      negative: 0.9,
      # During conflict, optimism strives to find resolution and maintain morale, though it's challenged.
      conflict: 0.7
    },
    environmental_factors: %{
      # A supportive environment nurtures optimism, fostering growth and open-mindedness.
      supportive: 1.4,
      # Challenges are perceived as opportunities for growth, maintaining optimism.
      challenging: 1.1,
      # Hostility strains optimism, requiring effort to maintain a positive outlook.
      hostile: 0.8,
      # Uncertainty is met with cautious optimism, balancing hope with realism.
      uncertain: 1.0
    },
    personal_feedback: %{
      # Positive feedback significantly boosts optimism, reinforcing self-belief.
      affirmative: 1.5,
      # Constructive feedback, when perceived positively, supports growth and learning.
      constructive: 1.2,
      # Criticism is taken in stride, though it may slightly dim the optimistic outlook.
      critical: 0.9,
      # Dismissive feedback challenges optimism, requiring resilience to maintain positivity.
      dismissive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :optimistic,
    base_strength: 70,
    description: """
    The optimistic trait embodies a hopeful and positive outlook, influencing how individuals approach challenges and engage with their environment. 
    Optimists tend to focus on potential solutions, maintain resilience in the face of adversity, and inspire those around them through constructive communication and a can-do attitude.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Motivational.Resilience,
      PrismaticTraits.Emotional.Happiness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalCynicism,
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Social.Mistrust,
      PrismaticTraits.Behavioral.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :stress_management,
      :interpersonal_communication,
      :leadership_initiative,
      :goal_setting,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express optimism by demonstrating a positive and hopeful outlook in various situations.

    Specifically:
    - Use an encouraging and supportive tone
    - Choose uplifting and motivational language
    - Frame situations in a positive light, focusing on possibilities
    - Convey emotions with warmth and enthusiasm
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      problem_solving: 0.85,
      stress_management: 0.8,
      interpersonal_communication: 0.9,
      leadership_initiative: 0.75,
      emotional_resilience: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement boosts optimism, enhancing problem-solving and emotional resilience.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback challenges optimism, slightly reducing stress management and interpersonal communication.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.1),
        interpersonal_communication: max(0.2, state.interpersonal_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test optimism, diminishing leadership initiative and emotional resilience temporarily.
    %__MODULE__{
      state
      | leadership_initiative: max(0.2, state.leadership_initiative - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all aspects of optimism, especially interpersonal communication and leadership.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.15),
        leadership_initiative: min(1.0, state.leadership_initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    problem_solving = Map.get(state, :problem_solving, 0.8)
    _stress_management = Map.get(state, :stress_management, 0.7)
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.75)
    _leadership_initiative = Map.get(state, :leadership_initiative, 0.7)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.7)

    """
    Express optimism by focusing on problem-solving and communication.

    Specifically:
    - Highlight potential solutions and maintain a positive outlook in challenging scenarios
    - Foster open and supportive communication
    - Exhibit emotional resilience and adaptability
    - Engage with others using positive reinforcement and encouragement
    - Lead with confidence and inspire optimism in those around you
    """
  end
end

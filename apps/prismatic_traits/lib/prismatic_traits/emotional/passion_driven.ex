defmodule PrismaticTraits.Emotional.PassionDriven do
  @moduledoc """
  Passion_driven trait implementation representing an intense emotional commitment to pursuits and ideals.

  This trait reflects a tendency toward enthusiastic engagement and influences motivation, persistence, and emotional expression in various contexts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the passion, increasing engagement and enthusiasm
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen enthusiasm, but the passion remains resilient
      negative: 0.7,
      # During conflicts, passion may manifest as intense drive to resolve issues or defend ideals
      conflict: 0.6
    },
    task_nature: %{
      # Passion-driven individuals thrive on challenges, increasing their engagement
      challenging: 1.4,
      # Routine tasks may lessen enthusiasm, but persistence remains
      routine: 0.9,
      # Creativity sparks passion, leading to heightened motivation and innovative thinking
      creative: 1.5,
      # Analytical tasks are approached with steady focus, providing a balanced engagement
      analytical: 1.0
    },
    emotional_climate: %{
      # A supportive climate enhances passion, boosting morale and collaboration
      supportive: 1.3,
      # Indifference can slightly reduce passion but not extinguish it
      indifferent: 0.9,
      # Hostility challenges the passion, often leading to defensive or assertive responses
      hostile: 0.6,
      # Encouragement amplifies passion, fostering greater creativity and perseverance
      encouraging: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :passion_driven,
    # Reflects a robust baseline intensity of passion-driven tendencies
    base_strength: 70,
    description: """
    The passion_driven trait embodies a fervent enthusiasm for ideas, people, and causes. 
    It influences behaviors such as proactive problem-solving, emotional expressiveness, and a relentless drive to achieve goals.
    Individuals with this trait often exhibit dynamic communication styles and a preference for environments that challenge and inspire them.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Motivational.Persistence,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Motivational.Apathy,
      PrismaticTraits.Social.Introversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :motivation_levels,
      :creative_expression,
      :conflict_resolution_approach,
      :communication_style
    ],
    prompt_instructions: """
    Express passion_driven traits through lively and engaging narratives.

    Specifically:
    - Use vibrant and emotive language to convey enthusiasm
    - Choose words that inspire and motivate, focusing on possibilities
    - Frame perspectives in terms of potential and growth
    - Express emotions openly and with intensity
    - Approach interactions with energy and a focus on collaboration and innovation
    """,
    state: [
      emotional_resilience: 0.8,
      motivation_levels: 0.85,
      creative_expression: 0.9,
      conflict_resolution_approach: 0.75,
      communication_style: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances motivation and emotional resilience, reinforcing passion-driven behaviors
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        motivation_levels: min(1.0, state.motivation_levels + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Creative challenges stimulate passion, leading to increased creative expression and motivation
    %__MODULE__{
      state
      | creative_expression: min(1.0, state.creative_expression + 0.15),
        motivation_levels: min(1.0, state.motivation_levels + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can stress emotional resilience but also activate passionate problem-solving
    %__MODULE__{
      state
      | emotional_resilience: max(0.3, state.emotional_resilience - 0.1),
        conflict_resolution_approach: min(1.0, state.conflict_resolution_approach + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might slightly lower motivation but do not significantly impact passion-driven traits
    %__MODULE__{
      state
      | motivation_levels: max(0.7, state.motivation_levels - 0.05),
        creative_expression: max(0.7, state.creative_expression - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.8)
    motivation_levels = Map.get(state, :motivation_levels, 0.85)
    # Unused in instructions
    _creative_expression = Map.get(state, :creative_expression, 0.9)

    """
    Express passion_driven by embracing challenges and seeking inspiration in every task.

    Specifically:
    - Channel your emotional resilience to push through obstacles with determination
    - Let your high motivation levels guide you in pursuing ambitious goals
    - Maintain an energetic and encouraging tone to inspire those around you
    - Approach each interaction with an open heart and a willingness to collaborate
    - Frame your narratives around growth, potential, and the power of passion
    """
  end
end

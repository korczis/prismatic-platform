defmodule PrismaticTraits.Emotional.Independence do
  @moduledoc """
  Independence trait implementation representing the ability to maintain emotional autonomy and self-sufficiency.

  This trait reflects a tendency toward self-reliance and influences decision-making, problem-solving, and interpersonal interactions without undue influence from others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in self-reliance and decision-making.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may challenge self-sufficiency but do not easily sway independence.
      negative: 0.8,
      # During conflict, independence may manifest as resistance to external pressure.
      conflict: 0.7
    },
    emotional_environment: %{
      # A supportive environment enhances the feeling of secure independence.
      supportive: 1.3,
      # Baseline
      indifferent: 1.0,
      # Hostile environments may test emotional independence heavily.
      hostile: 0.6,
      # Chaos might trigger a stronger reliance on internal resources to maintain stability.
      chaotic: 0.7
    },
    decision_context: %{
      # Autonomy in decision-making reinforces independent tendencies.
      autonomous: 1.4,
      # Baseline
      collaborative: 1.0,
      # Being directed can suppress the expression of independence.
      directive: 0.6,
      # Restrictive contexts are challenging to navigate for highly independent individuals.
      restrictive: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :independence,
    base_strength: 75,
    description: """
    Emotional Independence is characterized by a strong sense of self and the ability to maintain autonomy in thoughts and actions.
    It influences behaviors such as self-directed learning, resilience in the face of opposition, and a preference for self-governance.
    Individuals with this trait often exhibit confidence in their own judgment and a desire for minimal dependency on others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Resilience,
      PrismaticTraits.Behavioral.SelfDiscipline
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Dependency,
      PrismaticTraits.Behavioral.Conformity,
      PrismaticTraits.Cognitive.RigidThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :interpersonal_boundaries,
      :self_confidence,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express emotional independence with a focus on self-reliance and autonomy.

    Specifically:
    - Maintain a confident and assured tone
    - Use language that reinforces self-sufficiency and individual capability
    - Frame interactions from the perspective of personal empowerment
    - Emphasize emotional balance and self-control
    - Approach interactions with a mindset of personal integrity and authenticity
    """,
    state: [
      self_reliance: 0.8,
      emotional_resilience: 0.75,
      decision_making_autonomy: 0.85,
      interpersonal_boundaries: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance emotional resilience and self-reliance.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        self_reliance: min(1.0, state.self_reliance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might test interpersonal boundaries but can strengthen decision-making autonomy.
    %__MODULE__{
      state
      | interpersonal_boundaries: max(0.5, state.interpersonal_boundaries - 0.1),
        decision_making_autonomy: min(1.0, state.decision_making_autonomy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # Restrictive environments challenge self-reliance and decision-making autonomy.
    %__MODULE__{
      state
      | self_reliance: max(0.4, state.self_reliance - 0.2),
        decision_making_autonomy: max(0.5, state.decision_making_autonomy - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :autonomous_decision}) do
    # Making autonomous decisions strengthens self-reliance and decision-making autonomy.
    %__MODULE__{
      state
      | self_reliance: min(1.0, state.self_reliance + 0.1),
        decision_making_autonomy: min(1.0, state.decision_making_autonomy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_reliance = Map.get(state, :self_reliance, 0.8)
    decision_making_autonomy = Map.get(state, :decision_making_autonomy, 0.85)

    """
    Express independence by emphasizing your ability to rely on yourself and make autonomous decisions.

    Specifically:
    - Highlight your confidence in navigating challenges independently
    - Use assertive and self-assured language to convey capability
    - Emphasize the importance of personal agency in decision-making
    - Focus on maintaining clear and respectful interpersonal boundaries
    - Approach situations with a mindset of adaptability and resilience
    """
  end
end

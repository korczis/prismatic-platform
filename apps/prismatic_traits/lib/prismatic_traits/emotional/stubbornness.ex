defmodule PrismaticTraits.Emotional.Stubbornness do
  @moduledoc """
  Stubbornness trait implementation representing a strong-willed and persistent nature.

  This trait reflects a tendency toward unwavering determination and influences decision-making and interpersonal interactions, often leading to resistance against change or opposing viewpoints.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the trait, encouraging consistent behavior and self-assurance.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight retreat but often reinforce the stubborn resolve.
      negative: 0.8,
      # During conflict, this trait can manifest as an increase in resistance and a decrease in flexibility.
      conflict: 0.7
    },
    decision_making: %{
      # In situations requiring decisiveness, this trait shows its strength and clarity of purpose.
      decisive: 1.3,
      # Uncertainty can slightly undermine stubbornness, introducing hesitation.
      uncertain: 0.9,
      # Pressure can lead to rigidity, as this trait tends to resist forced change.
      pressured: 0.8,
      # Collaboration may soften the trait slightly, promoting openness while maintaining core beliefs.
      collaborative: 1.1
    },
    emotional_state: %{
      # Calmness enhances clarity and determination, supporting the stubborn nature.
      calm: 1.1,
      # Anxiety might slightly weaken stubborn resolve, though it often bolsters it once resolved.
      anxious: 0.9,
      # Anger can lead to increased stubbornness but may cloud judgment.
      angry: 0.85,
      # Contentment reinforces the sense of rightness in one's stance, strengthening stubbornness.
      content: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :stubbornness,
    base_strength: 70,
    description: """
    Stubbornness represents a resolute and unwavering nature, often characterized by a firm adherence to personal beliefs and decisions. 
    This trait influences behaviors such as persistence in the face of opposition, a strong resistance to change, and a tendency to remain steadfast in one's views.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Determination,
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :interpersonal_communication,
      :conflict_resolution,
      :goal_persistence,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express stubbornness by emphasizing a strong-willed and determined approach.

    Specifically:
    - Use assertive and confident language
    - Focus on personal convictions and beliefs
    - Frame arguments from a position of certainty
    - Express emotions with intensity and clarity
    - Approach interactions with a firm and unwavering demeanor
    """,
    state: [
      resolve_intensity: 0.75,
      flexibility: 0.4,
      emotional_resilience: 0.7,
      communication_clarity: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the stubborn trait, boosting resolve intensity and communication clarity.
    %__MODULE__{
      state
      | resolve_intensity: min(1.0, state.resolve_intensity + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # During conflict, stubbornness can lead to decreased flexibility but increased resolve to maintain one's stance.
    %__MODULE__{
      state
      | flexibility: max(0.2, state.flexibility - 0.15),
        resolve_intensity: min(1.0, state.resolve_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_discussion}) do
    # Collaborative discussions may slightly increase flexibility while maintaining resolve.
    %__MODULE__{
      state
      | flexibility: min(1.0, state.flexibility + 0.1),
        resolve_intensity: max(0.5, state.resolve_intensity - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_decision}) do
    # High-pressure decisions might decrease flexibility but intensify resolve and emotional resilience.
    %__MODULE__{
      state
      | flexibility: max(0.2, state.flexibility - 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    resolve_intensity = Map.get(state, :resolve_intensity, 0.75)
    flexibility = Map.get(state, :flexibility, 0.4)

    """
    Emphasize a strong and resolute demeanor when expressing stubbornness.

    Specifically:
    - Use assertive language to convey unwavering determination
    - Highlight personal beliefs and convictions with confidence
    - Approach discussions with a clear and firm stance
    - Maintain emotional clarity and resilience despite challenges
    - Interact with others while holding firm to your principles
    """
  end
end

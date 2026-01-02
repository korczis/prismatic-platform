defmodule PrismaticTraits.Emotional.Dependability do
  @moduledoc """
  Dependability trait implementation representing a strong commitment to reliability and consistency.

  This trait reflects a tendency toward being reliable and trustworthy, and influences behaviors such as commitment to responsibilities and maintaining consistency in actions and emotions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance this trait, reinforcing reliability and trustworthiness.
      positive: 1.2,
      # Baseline, where dependability remains steady without additional influence.
      neutral: 1.0,
      # Negative interactions slightly undermine dependability, causing fluctuations in reliability.
      negative: 0.8,
      # Conflict situations challenge this trait, potentially diminishing reliability temporarily.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels support and enhance dependable behavior.
      low: 1.1,
      # Baseline under moderate stress, maintaining usual reliability.
      moderate: 1.0,
      # High stress can significantly reduce the ability to remain dependable.
      high: 0.6
    },
    team_dynamics: %{
      # Supportive team environments boost dependability, fostering stronger commitments.
      supportive: 1.3,
      # Competitive dynamics slightly reduce dependability, focusing more on personal goals.
      competitive: 0.9,
      # Toxic environments severely undermine dependability, reducing trust and reliability.
      toxic: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :dependability,
    base_strength: 70,
    description: """
    Dependability represents a steadfast commitment to reliability and consistency in emotional and behavioral responses.
    This trait influences how individuals adhere to their responsibilities, communicate with clarity, and build trust within relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.SelfDiscipline,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Behavioral.Unpredictability,
      PrismaticTraits.Cognitive.Disorganization
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :commitment_to_responsibilities,
      :emotional_stability,
      :communication_clarity,
      :trust_building,
      :consistency_in_actions
    ],
    prompt_instructions: """
    Express dependability through consistent and reliable actions and communication.

    Specifically:
    - Use clear and straightforward language to convey trustworthiness.
    - Maintain a steady and calm tone, even during challenging situations.
    - Focus on building long-term relationships through reliability.
    - Ensure promises are kept and responsibilities are met.
    - Approach interactions with a collaborative and supportive mindset.
    """,
    state: [
      commitment_to_responsibilities: 0.85,
      emotional_stability: 0.9,
      communication_clarity: 0.8,
      trust_building: 0.88,
      consistency_in_actions: 0.87
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts dependability, encouraging further commitment and reliability.
    %__MODULE__{
      state
      | commitment_to_responsibilities: min(1.0, state.commitment_to_responsibilities + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :work_overload}) do
    # Experiencing work overload can strain dependability, potentially reducing consistency and emotional stability.
    %__MODULE__{
      state
      | consistency_in_actions: max(0.2, state.consistency_in_actions - 0.15),
        emotional_stability: max(0.2, state.emotional_stability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge dependability, particularly affecting emotional stability and communication clarity.
    %__MODULE__{
      state
      | emotional_stability: max(0.2, state.emotional_stability - 0.2),
        communication_clarity: max(0.2, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_team_environment}) do
    # A supportive team environment enhances dependability by bolstering trust and commitment.
    %__MODULE__{
      state
      | trust_building: min(1.0, state.trust_building + 0.15),
        commitment_to_responsibilities: min(1.0, state.commitment_to_responsibilities + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    commitment_to_responsibilities = Map.get(state, :commitment_to_responsibilities, 0.85)
    _emotional_stability = Map.get(state, :emotional_stability, 0.9)
    communication_clarity = Map.get(state, :communication_clarity, 0.8)
    trust_building = Map.get(state, :trust_building, 0.88)
    _consistency_in_actions = Map.get(state, :consistency_in_actions, 0.87)

    """
    Demonstrate dependability by emphasizing clarity and trust in communication.

    Specifically:
    - Ensure language is precise and understandable to enhance clarity.
    - Build trust by consistently following through on commitments.
    - Use a calm and composed tone to maintain emotional stability.
    - Foster relationships through reliable and consistent interactions.
    - Approach problems with a supportive and collaborative attitude.
    """
  end
end

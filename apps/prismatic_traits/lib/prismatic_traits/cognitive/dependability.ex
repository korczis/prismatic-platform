defmodule PrismaticTraits.Cognitive.Dependability do
  @moduledoc """
  Dependability trait implementation representing a steadfast and reliable nature.

  This trait reflects a tendency toward consistency, responsibility, and trustworthiness, influencing behaviors such as reliability in commitments and predictability in performance.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `reliability_index` - Reliability index (0.0 to 1.0)
  - `consistency_level` - Consistency level (0.0 to 1.0)
  - `trustworthiness_factor` - Trustworthiness factor (0.0 to 1.0)
  - `responsibility_score` - Responsibility score (0.0 to 1.0)
  - `predictability_coefficient` - Predictability coefficient (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          reliability_index: float(),
          consistency_level: float(),
          trustworthiness_factor: float(),
          responsibility_score: float(),
          predictability_coefficient: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the feeling of reliability and trust.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can slightly undermine the perception of reliability.
      negative: 0.7,
      # During conflict, this trait may manifest defensively, lowering dependability.
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks are executed with high reliability.
      simple: 1.2,
      # Baseline
      moderate: 1.0,
      # Complexity can challenge dependability, requiring more cognitive resources.
      complex: 0.85,
      # Chaotic environments strain dependability, reducing effectiveness.
      chaotic: 0.7
    },
    stress_level: %{
      # Low stress enhances reliability and dependability.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress can decrease dependability due to increased pressure.
      high: 0.75,
      # Extreme stress significantly impairs the ability to remain dependable.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :dependability,
    base_strength: 70,
    description: """
    The dependability trait encapsulates a strong inclination toward reliability and consistency in actions and decisions. 
    Individuals with a high level of this trait are often seen as trustworthy and responsible, influencing behaviors that are methodical and reliable. 
    They tend to approach tasks with a focus on consistent performance and adherence to commitments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Diligence,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.OrganizationalSkill,
      PrismaticTraits.Cognitive.Perseverance
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :commitment_fulfillment,
      :consistency_in_behavior,
      :predictability,
      :responsibility_taking
    ],
    prompt_instructions: """
    Express dependability by maintaining a consistent and reliable demeanor.

    Specifically:
    - Use a steady and reassuring tone, avoiding abrupt changes in style.
    - Choose words that convey trust and reliability, avoiding ambiguity.
    - Frame perspectives around consistency and follow-through.
    - Show confidence and calm, even under pressure.
    - Approach interactions with a focus on reliability and fulfilling commitments.
    """,
    state: [
      reliability_index: 0.85,
      consistency_level: 0.8,
      trustworthiness_factor: 0.9,
      responsibility_score: 0.75,
      predictability_coefficient: 0.8
    ]

  @impl true
@doc """
Handles the successful_commitment event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Dependability{}
    iex> event = %{type: :successful_commitment}
    iex> updated_state = PrismaticTraits.Cognitive.Dependability.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Dependability)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_commitment}) do

    # A successful commitment increases the reliability and trustworthiness perceptions.
    %__MODULE__{
      state
      | reliability_index: min(1.0, state.reliability_index + 0.1),
        trustworthiness_factor: min(1.0, state.trustworthiness_factor + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :missed_deadline}) do
    # Missing a deadline decreases the consistency and predictability metrics.
    %__MODULE__{
      state
      | consistency_level: max(0.2, state.consistency_level - 0.15),
        predictability_coefficient: max(0.2, state.predictability_coefficient - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can lower the reliability index and responsibility score.
    %__MODULE__{
      state
      | reliability_index: max(0.3, state.reliability_index - 0.2),
        responsibility_score: max(0.3, state.responsibility_score - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts trustworthiness and consistency.
    %__MODULE__{
      state
      | trustworthiness_factor: min(1.0, state.trustworthiness_factor + 0.1),
        consistency_level: min(1.0, state.consistency_level + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Dependability.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Dependability.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    reliability_index = Map.get(state, :reliability_index, 0.85)
    consistency_level = Map.get(state, :consistency_level, 0.8)

    """
    Emphasize dependability by highlighting reliability and consistent performance.

    For example:
    - Ensure your communication reflects reliability, with a reliability index of #{reliability_index}.
    - Maintain consistency in your interactions, aiming for a consistency level of #{consistency_level}.
    - Approach tasks with a sense of responsibility and commitment.
    - Reinforce trust by being predictable and dependable in all situations.
    - Utilize a steady tone and clear language to convey assurance and reliability.
    """
  end
end

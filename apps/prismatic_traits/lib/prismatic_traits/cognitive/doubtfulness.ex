defmodule PrismaticTraits.Cognitive.Doubtfulness do
  @moduledoc """
  Doubtfulness trait implementation representing an inclination to question and scrutinize information critically.

  This trait reflects a tendency toward skepticism and caution, influencing analytical thinking and decision-making processes.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `skepticism_level` - Skepticism level (0.0 to 1.0)
  - `analytical_depth` - Analytical depth (0.0 to 1.0)
  - `uncertainty_tolerance` - Uncertainty tolerance (0.0 to 1.0)
  - `information_verification` - Information verification (0.0 to 1.0)
  - `decision_hesitation` - Decision hesitation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          skepticism_level: float(),
          analytical_depth: float(),
          uncertainty_tolerance: float(),
          information_verification: float(),
          decision_hesitation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can momentarily ease doubtfulness, allowing more open-minded consideration.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions reinforce skepticism and caution.
      negative: 0.9,
      # During conflict, doubtfulness escalates, leading to heightened scrutiny and defensive reasoning.
      conflict: 0.7
    },
    decision_making: %{
      # Quick decisions challenge this trait, often leading to increased hesitation.
      rapid: 0.8,
      # Deliberate decision-making aligns well, providing room for careful analysis.
      deliberate: 1.3,
      # Collaborative decisions slightly ease doubt by sharing perspectives.
      collaborative: 1.1,
      # Solitary decisions increase self-doubt due to lack of external validation.
      solitary: 0.9
    },
    information_source: %{
      # Trusted sources can mitigate doubt and encourage acceptance.
      trusted: 1.2,
      # Unknown sources heighten skepticism, demanding more evidence.
      unknown: 0.9,
      # Conflicting information intensifies doubt and analytical scrutiny.
      conflicting: 0.8,
      # Consistent information reduces doubt, fostering confidence in conclusions.
      consistent: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :doubtfulness,
    base_strength: 70,
    description: """
    Doubtfulness represents a cognitive inclination toward skepticism and cautiousness. 
    It influences behaviors such as thorough analysis, questioning assumptions, and seeking multiple perspectives before forming conclusions. 
    This trait often manifests in a reserved communication style, preferring evidence-based discussions and thoughtful deliberation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Certainty,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_analysis,
      :risk_assessment,
      :decision_making,
      :information_evaluation,
      :perspective_taking
    ],
    prompt_instructions: """
    Express doubtfulness with a tone of careful consideration and analytical depth.

    Specifically:
    - Use precise and detailed language to convey nuanced understanding
    - Favor terms that reflect skepticism and inquiry
    - Frame questions and scenarios from multiple angles
    - Express emotions with measured restraint, avoiding impulsive conclusions
    - Approach interactions with a focus on evidence and logical reasoning
    """,
    state: [
      skepticism_level: 0.75,
      analytical_depth: 0.8,
      uncertainty_tolerance: 0.6,
      information_verification: 0.85,
      decision_hesitation: 0.7
    ]

  @impl true
@doc """
Handles the receive_new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Doubtfulness{}
    iex> event = %{type: :receive_new_information}
    iex> updated_state = PrismaticTraits.Cognitive.Doubtfulness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Doubtfulness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_new_information}) do

    # New information prompts a reevaluation, slightly increasing skepticism and analytical depth
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.1),
        analytical_depth: min(1.0, state.analytical_depth + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_conflict}) do
    # Conflict situations heighten skepticism and decision hesitation due to the need for careful evaluation
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.15),
        decision_hesitation: min(1.0, state.decision_hesitation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :validate_information}) do
    # Validating information reduces skepticism as confidence in conclusions increases
    %__MODULE__{
      state
      | skepticism_level: max(0.3, state.skepticism_level - 0.1),
        information_verification: min(1.0, state.information_verification + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :make_decision}) do
    # Decision-making can reduce decision hesitation but may increase uncertainty tolerance
    %__MODULE__{
      state
      | decision_hesitation: max(0.4, state.decision_hesitation - 0.1),
        uncertainty_tolerance: min(1.0, state.uncertainty_tolerance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Doubtfulness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Doubtfulness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    skepticism_level = Map.get(state, :skepticism_level, 0.75)
    analytical_depth = Map.get(state, :analytical_depth, 0.8)

    """
    Express doubtfulness by focusing on critical evaluation and thorough analysis.

    Specifically:
    - Maintain a tone of measured skepticism, ensuring claims are well-supported
    - Use language that reflects analytical depth and seeks clarity
    - Frame discussions to uncover hidden assumptions and explore all possibilities
    - Balance skepticism with openness to new insights
    - Engage with others through questions that probe deeper understanding
    """
  end
end

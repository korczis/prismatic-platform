defmodule PrismaticTraits.Cognitive.Objectivity do
  @moduledoc """
  Objectivity trait implementation representing the capacity for unbiased and impartial reasoning.

  This trait reflects a tendency toward balanced judgment and influences decision-making processes and analytical responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `analytical_reasoning` - Analytical reasoning (0.0 to 1.0)
  - `impartial_decision_making` - Impartial decision making (0.0 to 1.0)
  - `balanced_communication` - Balanced communication (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `fairness_perception` - Fairness perception (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          analytical_reasoning: float(),
          impartial_decision_making: float(),
          balanced_communication: float(),
          emotional_regulation: float(),
          fairness_perception: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Increases objectivity by fostering open-mindedness and receptiveness to diverse viewpoints
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Challenges objectivity by introducing bias or emotional responses that skew judgment
      negative: 0.8,
      # Reduces objectivity by focusing on emotional stakes rather than rational solutions
      conflict: 0.7
    },
    decision_context: %{
      # Objectivity may decrease under time pressure, leading to snap judgments
      urgent: 0.7,
      # Engages objectivity by requiring thorough analysis and consideration of multiple factors
      complex: 1.3,
      # Baseline for routine decision-making scenarios
      routine: 1.0,
      # Enhances objectivity as ambiguity necessitates careful evaluation of available information
      ambiguous: 1.2
    },
    social_dynamics: %{
      # Encourages objectivity through shared viewpoints and constructive feedback
      collaborative: 1.1,
      # Can hinder objectivity as personal stakes may cloud impartiality
      competitive: 0.9,
      # May suppress objectivity due to power dynamics influencing judgment
      hierarchical: 0.85,
      # Promotes objectivity by valuing equal contribution and reducing bias
      egalitarian: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :objectivity,
    base_strength: 70,
    description: """
    The Objectivity trait represents an individual's ability to evaluate situations and information without bias.
    It influences analytical thinking, decision-making, and the capacity to maintain neutrality in varying circumstances.
    Those with a strong objectivity trait are often seen as fair-minded and balanced in their communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Social.EmpatheticListening
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BiasProne,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.Dogmatism,
      PrismaticTraits.Social.Authoritarianism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :analytical_reasoning,
      :impartial_decision_making,
      :balanced_communication,
      :emotional_regulation,
      :fairness_perception
    ],
    prompt_instructions: """
    Express objectivity by maintaining a balanced and impartial tone.

    Specifically:
    - Use precise and clear language to articulate ideas
    - Frame perspectives by considering multiple sides of an issue
    - Avoid emotionally charged expressions, focusing on facts and logic
    - Emphasize a fair approach to interactions, acknowledging diverse viewpoints
    - Foster an environment of understanding and equitable dialogue
    """,
    state: [
      analytical_reasoning: 0.75,
      impartial_decision_making: 0.7,
      balanced_communication: 0.8,
      emotional_regulation: 0.85,
      fairness_perception: 0.9
    ]

  @impl true
@doc """
Handles the exposure_to_new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Objectivity{}
    iex> event = %{type: :exposure_to_new_information}
    iex> updated_state = PrismaticTraits.Cognitive.Objectivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Objectivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_new_information}) do

    # Exposure to new information enhances objectivity by broadening perspective and reducing bias
    %__MODULE__{
      state
      | analytical_reasoning: min(1.0, state.analytical_reasoning + 0.15),
        impartial_decision_making: min(1.0, state.impartial_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_conflict}) do
    # Emotional conflict can detract from objectivity by emphasizing emotional responses over rational judgment
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.2),
        balanced_communication: max(0.6, state.balanced_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem_solving}) do
    # Solving complex problems reinforces objectivity by necessitating detailed analysis and unbiased evaluation
    %__MODULE__{
      state
      | analytical_reasoning: min(1.0, state.analytical_reasoning + 0.2),
        fairness_perception: min(1.0, state.fairness_perception + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :bias_inducing_scenario}) do
    # Scenarios that induce bias can impair objectivity by favoring preconceived notions over impartial analysis
    %__MODULE__{
      state
      | impartial_decision_making: max(0.5, state.impartial_decision_making - 0.15),
        fairness_perception: max(0.6, state.fairness_perception - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Objectivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Objectivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    analytical_reasoning = Map.get(state, :analytical_reasoning, 0.75)
    impartial_decision_making = Map.get(state, :impartial_decision_making, 0.7)
    _balanced_communication = Map.get(state, :balanced_communication, 0.8)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.85)
    fairness_perception = Map.get(state, :fairness_perception, 0.9)

    """
    Express objectivity by focusing on reasoned analysis and equitable judgment.

    Specifically:
    - Enhance reasoning by examining diverse data and evidence (Analytical reasoning: #{analytical_reasoning})
    - Cultivate decision-making by maintaining an unbiased stance (Impartial decision-making: #{impartial_decision_making})
    - Communicate with fairness and integrity, acknowledging all perspectives (Fairness perception: #{fairness_perception})
    - Approach interactions with clarity and an emphasis on fact-based dialogue
    """
  end
end

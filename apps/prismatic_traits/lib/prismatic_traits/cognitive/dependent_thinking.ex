defmodule PrismaticTraits.Cognitive.DependentThinking do
  @moduledoc """
  Dependent_thinking trait implementation representing a cognitive style that relies on external validation and context for decision-making.

  This trait reflects a tendency toward seeking guidance and confirmation from others and influences how individuals approach problem-solving and decision-making processes.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `confidence_levels` - Confidence levels (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          information_processing: float(),
          emotional_resilience: float(),
          confidence_levels: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Increases trust and reliance on external feedback
      positive: 1.2,
      # Baseline level of dependency on external inputs
      neutral: 1.0,
      # Leads to increased uncertainty and hesitation
      negative: 0.8,
      # Triggers defensive mechanisms and reliance on past patterns
      conflict: 0.7
    },
    decision_environment: %{
      # Encourages confidence and adherence to established protocols
      structured: 1.3,
      # Maintains a balanced approach with room for adaptation
      flexible: 1.0,
      # Heightens anxiety and need for external direction
      chaotic: 0.6,
      # Boosts assurance and openness to collaborative input
      supportive: 1.4
    },
    feedback_style: %{
      # Maximizes growth and willingness to explore new avenues
      constructive: 1.5,
      # Diminishes self-confidence and increases dependency
      dismissive: 0.6,
      # Fosters confusion and reliance on authoritative sources
      ambiguous: 0.8,
      # Promotes clarity and ease in decision-making
      explicit: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :dependent_thinking,
    base_strength: 70,
    description: """
    Dependent thinking is characterized by a reliance on external inputs for validation and guidance. 
    This trait influences how individuals process information, approach challenges, and make decisions, 
    often seeking reassurance and clarity from others to bolster their confidence.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CollaborativeThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.SocialIntuition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Cognitive.SkepticalThinking,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :information_processing,
      :emotional_resilience,
      :confidence_levels
    ],
    prompt_instructions: """
    Express dependent thinking by emphasizing the need for external validation and collaborative input.

    Specifically:
    - Use a supportive and inclusive tone
    - Choose words that convey openness to suggestions
    - Frame perspectives with a focus on collective understanding
    - Express emotions with vulnerability and receptiveness
    - Approach interactions with a mindset open to guidance and feedback
    """,
    state: [
      decision_making: 0.6,
      problem_solving: 0.7,
      information_processing: 0.65,
      emotional_resilience: 0.5,
      confidence_levels: 0.6
    ]

  @impl true
@doc """
Handles the feedback_received event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DependentThinking{}
    iex> event = %{type: :feedback_received}
    iex> updated_state = PrismaticTraits.Cognitive.DependentThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DependentThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :feedback_received}) do

    # Positive feedback boosts confidence and decision-making, enhancing reliance on trusted sources
    %__MODULE__{
      state
      | confidence_levels: min(1.0, state.confidence_levels + 0.2),
        decision_making: min(1.0, state.decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge_encountered}) do
    # Challenges without immediate support decrease confidence and increase dependence on external input
    %__MODULE__{
      state
      | confidence_levels: max(0.3, state.confidence_levels - 0.2),
        emotional_resilience: max(0.4, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support enhances problem-solving abilities and emotional resilience
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback impacts confidence and decision-making negatively
    %__MODULE__{
      state
      | confidence_levels: max(0.2, state.confidence_levels - 0.25),
        decision_making: max(0.3, state.decision_making - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DependentThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DependentThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    confidence_levels = Map.get(state, :confidence_levels, 0.6)
    problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express dependent thinking by focusing on the need for collaborative support and shared understanding.

    Specifically:
    - Use a patient and encouraging tone throughout
    - Choose words that emphasize cooperation and mutual gains
    - Frame discussions with an openness to diverse viewpoints
    - Express emotions with warmth and sincerity
    - Engage in interactions with curiosity and a readiness to incorporate feedback
    """
  end
end

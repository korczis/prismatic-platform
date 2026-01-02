defmodule PrismaticTraits.Cognitive.Resilient do
  @moduledoc """
  Resilient trait implementation representing an individual's capacity to adapt and recover from challenges.

  This trait reflects a tendency toward perseverance, adaptability, and influences emotional stability and problem-solving approaches in the face of adversity.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_stability` - Emotional stability (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `focus_under_pressure` - Focus under pressure (0.0 to 1.0)
  - `adaptive_thinking` - Adaptive thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_stability: float(),
          problem_solving: float(),
          focus_under_pressure: float(),
          adaptive_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster resilience by reinforcing confidence and support.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Resilience may be challenged by negativity but often finds ways to maintain stability.
      negative: 0.7,
      # During conflict, resilience manifests as calmness and a focus on resolution.
      conflict: 0.6
    },
    environmental_stress: %{
      # Low stress environments allow resilience to thrive, increasing adaptability.
      low: 1.2,
      # Baseline
      medium: 1.0,
      # High stress can test resilience, possibly reducing short-term adaptability.
      high: 0.5
    },
    support_system: %{
      # A strong support system significantly enhances resilience, providing emotional and practical support.
      strong: 1.4,
      # Moderate support maintains baseline resilience.
      moderate: 1.1,
      # Weak support could slightly undermine resilience but not entirely deplete it.
      weak: 0.8,
      # Absence of support requires resilience to be self-sustaining, often decreasing its effectiveness.
      absent: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :resilient,
    base_strength: 70,
    description: """
    The Resilient trait encapsulates an individual's ability to withstand and recover from difficulties and setbacks. It promotes a proactive problem-solving mindset, allowing for adaptive thinking and emotional regulation during challenging times. Resilient individuals often demonstrate a calm demeanor under pressure and are skilled at maintaining focus and optimism.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptable,
      PrismaticTraits.Cognitive.Optimistic,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Pessimistic,
      PrismaticTraits.Cognitive.Rigid,
      PrismaticTraits.Cognitive.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_stability,
      :problem_solving,
      :focus_under_pressure,
      :adaptive_thinking
    ],
    prompt_instructions: """
    Express resilience by emphasizing calmness and adaptability in your approach.

    Specifically:
    - Maintain a reassuring and steady tone
    - Use language that conveys confidence and composure
    - Frame challenges as opportunities for growth
    - Express emotions with balanced optimism
    - Approach interactions with patience and understanding
    """,
    state: [
      emotional_stability: 0.8,
      problem_solving: 0.75,
      focus_under_pressure: 0.7,
      adaptive_thinking: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Resilient{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Resilient.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Resilient)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces resilience, enhancing emotional stability and problem-solving capacity.
    %__MODULE__{
      state
      | emotional_stability: min(1.0, state.emotional_stability + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback tests resilience, potentially reducing focus but stimulating adaptive thinking to overcome it.
    %__MODULE__{
      state
      | focus_under_pressure: max(0.5, state.focus_under_pressure - 0.2),
        adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress challenges emotional stability, requiring increased resilience to maintain problem-solving efficiency.
    %__MODULE__{
      state
      | emotional_stability: max(0.6, state.emotional_stability - 0.15),
        problem_solving: max(0.7, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Resilient.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Resilient.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_stability = Map.get(state, :emotional_stability, 0.8)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    focus_under_pressure = Map.get(state, :focus_under_pressure, 0.7)
    _adaptive_thinking = Map.get(state, :adaptive_thinking, 0.85)

    """
    Express resilience by maintaining emotional stability and focus under pressure.

    Specifically:
    - Ensure your tone remains calm and collected
    - Use language that reassures and instills confidence
    - Highlight the opportunity for growth in challenges
    - Balance emotions with a positive outlook
    - Interact with a composed and understanding approach
    """
  end
end

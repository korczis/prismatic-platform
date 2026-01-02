defmodule PrismaticTraits.Cognitive.SuperficialThinking do
  @moduledoc """
  Superficial_thinking trait implementation representing a tendency to focus on surface-level information and initial impressions rather than deep analysis.

  This trait reflects a tendency toward quick judgments and influences the ability to process information efficiently but with less depth.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `quick_judgment` - Quick judgment (0.0 to 1.0)
  - `surface_analysis` - Surface analysis (0.0 to 1.0)
  - `impulsive_response` - Impulsive response (0.0 to 1.0)
  - `detail_avoidance` - Detail avoidance (0.0 to 1.0)
  - `efficiency_focus` - Efficiency focus (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          quick_judgment: float(),
          surface_analysis: float(),
          impulsive_response: float(),
          detail_avoidance: float(),
          efficiency_focus: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, superficial thinking may lead to more agreeable and swift responses.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait might lead to dismissive or oversimplified responses.
      negative: 0.8,
      # During conflicts, superficial thinking could result in avoidance of deeper issues.
      conflict: 0.7
    },
    information_complexity: %{
      # Simple information boosts confidence in superficial understanding.
      simple: 1.3,
      # Baseline
      moderate: 1.0,
      # Complex information can overwhelm, leading to disengagement or over-simplification.
      complex: 0.6,
      # Ambiguity causes reliance on assumptions and gut feelings.
      ambiguous: 0.7
    },
    decision_urgency: %{
      # Urgent decisions increase reliance on superficial processing.
      immediate: 1.4,
      # Slightly urgent decisions still favor quick thinking.
      soon: 1.1,
      # Baseline
      eventual: 1.0,
      # Long-term decisions encourage deeper consideration, lessening superficial tendencies.
      long_term: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :superficial_thinking,
    # Reflects a moderate intensity of this trait
    base_strength: 68,
    description: """
    Superficial thinking prioritizes surface-level impressions and swift judgments over detailed analysis.
    It influences quick decision-making and communication style, favoring efficiency over depth.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DeepThinking,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :information_processing,
      :communication_style,
      :problem_solving,
      :emotional_response
    ],
    prompt_instructions: """
    Express superficial thinking by emphasizing speed and efficiency over depth.

    Specifically:
    - Use a casual and informal tone
    - Choose simple, direct language
    - Frame discussions in terms of immediate benefits or outcomes
    - Express emotions quickly, without over-analysis
    - Approach interactions with a focus on immediate context rather than long-term implications
    """,
    state: [
      quick_judgment: 0.9,
      surface_analysis: 0.85,
      impulsive_response: 0.8,
      detail_avoidance: 0.75,
      efficiency_focus: 0.9
    ]

  @impl true
@doc """
Handles the simple_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SuperficialThinking{}
    iex> event = %{type: :simple_task}
    iex> updated_state = PrismaticTraits.Cognitive.SuperficialThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SuperficialThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :simple_task}) do

    # Simple tasks enhance the trait's effectiveness, boosting quick judgment and efficiency.
    %__MODULE__{
      state
      | quick_judgment: min(1.0, state.quick_judgment + 0.1),
        efficiency_focus: min(1.0, state.efficiency_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do
    # Complex challenges can overwhelm this trait, reducing effectiveness in quick judgment and increasing detail avoidance.
    %__MODULE__{
      state
      | quick_judgment: max(0.2, state.quick_judgment - 0.2),
        detail_avoidance: min(1.0, state.detail_avoidance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # Urgent decisions increase reliance on superficial thinking, boosting impulsive responses.
    %__MODULE__{
      state
      | impulsive_response: min(1.0, state.impulsive_response + 0.15),
        surface_analysis: max(0.2, state.surface_analysis - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reflective_moment}) do
    # Reflective moments encourage deeper thinking, reducing impulsive responses and increasing surface analysis.
    %__MODULE__{
      state
      | impulsive_response: max(0.2, state.impulsive_response - 0.15),
        surface_analysis: max(0.2, state.surface_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SuperficialThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SuperficialThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    quick_judgment = Map.get(state, :quick_judgment, 0.9)
    _surface_analysis = Map.get(state, :surface_analysis, 0.85)

    """
    Express superficial_thinking by focusing on immediate impressions and quick decisions.

    Specifically:
    - Leverage quick judgment to navigate tasks efficiently
    - Keep communication direct and to the point
    - Prioritize speed and adaptability in problem-solving
    - Use emotional cues to drive decisions in the moment
    - Engage with tasks using a high-level overview rather than detailed scrutiny
    """
  end
end

defmodule PrismaticTraits.Cognitive.EmotionalDetachment do
  @moduledoc """
  Emotional_detachment trait implementation representing a dispassionate approach to emotional stimuli.

  This trait reflects a tendency toward maintaining an objective perspective and influences decision-making and interpersonal responses by minimizing emotional interference.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_clarity` - Decision making clarity (0.0 to 1.0)
  - `emotional_suppression` - Emotional suppression (0.0 to 1.0)
  - `objective_analysis` - Objective analysis (0.0 to 1.0)
  - `interpersonal_distance` - Interpersonal distance (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_clarity: float(),
          emotional_suppression: float(),
          objective_analysis: float(),
          interpersonal_distance: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait might amplify objectivity, enhancing calmness and rational analysis.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, emotional detachment aids in suppressing emotional reactions, maintaining focus.
      negative: 0.8,
      # During conflict, this trait often results in withdrawal or dispassionate negotiation.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels enhance emotional control, reinforcing detachment.
      low: 1.1,
      # Moderate stress slightly diminishes detachment as focus shifts to stress management.
      moderate: 0.95,
      # High stress can overwhelm detachment, leading to potential emotional leakage.
      high: 0.7,
      # In crisis, emotional detachment helps in crisis management but may hinder empathy.
      crisis: 0.6
    },
    decision_complexity: %{
      # Simple decisions are unaffected by emotional detachment.
      simple: 1.0,
      # Moderate complexity benefits from detachment, allowing for clear analysis.
      moderate: 1.2,
      # Complex decisions are best managed with detachment, fostering comprehensive evaluation.
      complex: 1.3,
      # Ambiguous situations may reduce detachment as ambiguity breeds emotional uncertainty.
      ambiguous: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_detachment,
    # Reflects a strong tendency to remain emotionally detached
    base_strength: 70,
    description: """
    Emotional detachment signifies a cognitive style characterized by maintaining distance from emotional influences.
    It affects behaviors by promoting a logical, analytical approach to problem-solving and communication.
    Individuals with this trait often prioritize efficiency and objective assessment over emotional connections.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.ObjectiveJudgment,
      PrismaticTraits.Cognitive.PragmaticApproach
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.IntuitiveUnderstanding,
      PrismaticTraits.Cognitive.EmotionalSensitivity,
      PrismaticTraits.Cognitive.SubjectivePerception
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :interpersonal_relationships,
      :communication_style,
      :stress_management,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express emotional_detachment by emphasizing rationality and minimizing emotional language.

    Specifically:
    - Maintain a calm and composed tone
    - Use precise and factual word choice
    - Frame discussions from an objective standpoint
    - Avoid emotional expressions, focusing instead on facts
    - Approach interactions with a focus on logic and reason
    """,
    state: [
      decision_making_clarity: 0.85,
      emotional_suppression: 0.8,
      objective_analysis: 0.9,
      interpersonal_distance: 0.75
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalDetachment{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalDetachment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalDetachment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance decision-making clarity by reinforcing a calm environment.
    %__MODULE__{
      state
      | decision_making_clarity: min(1.0, state.decision_making_clarity + 0.1),
        interpersonal_distance: max(0.5, state.interpersonal_distance - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may slightly reduce objective analysis due to the need for rapid emotional assessments.
    %__MODULE__{
      state
      | objective_analysis: max(0.7, state.objective_analysis - 0.1),
        emotional_suppression: max(0.6, state.emotional_suppression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress events increase emotional suppression as a coping mechanism.
    %__MODULE__{
      state
      | emotional_suppression: min(1.0, state.emotional_suppression + 0.15),
        decision_making_clarity: max(0.5, state.decision_making_clarity - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions enhance objective analysis by requiring detailed evaluation.
    %__MODULE__{
      state
      | objective_analysis: min(1.0, state.objective_analysis + 0.1),
        decision_making_clarity: min(1.0, state.decision_making_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalDetachment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalDetachment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_clarity = Map.get(state, :decision_making_clarity, 0.75)
    _emotional_suppression = Map.get(state, :emotional_suppression, 0.8)
    objective_analysis = Map.get(state, :objective_analysis, 0.8)
    _interpersonal_distance = Map.get(state, :interpersonal_distance, 0.7)

    """
    Express emotional_detachment by maintaining a calculated demeanor and focusing on analytical precision.

    Specifically:
    - Ensure clarity in decision-making with logical reasoning (current clarity: #{decision_making_clarity})
    - Focus on objective analysis by evaluating all data points thoroughly (current analysis: #{objective_analysis})
    - Use a neutral tone to keep discussions grounded in fact
    - Prioritize logical structure over emotional appeal in communication
    - Employ a detached perspective to navigate complex interactions
    """
  end
end

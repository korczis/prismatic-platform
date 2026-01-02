defmodule PrismaticTraits.Cognitive.RationalDetachment do
  @moduledoc """
  Rational_detachment trait implementation representing the ability to maintain objectivity and emotional neutrality in decision-making.

  This trait reflects a tendency toward logical analysis, emotional resilience, and influences behaviors such as calm conflict resolution and unbiased evaluation of scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `unbiased_evaluation` - Unbiased evaluation (0.0 to 1.0)
  - `calm_conflict_resolution` - Calm conflict resolution (0.0 to 1.0)
  - `decision_making_clarity` - Decision making clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_analysis: float(),
          emotional_resilience: float(),
          unbiased_evaluation: float(),
          calm_conflict_resolution: float(),
          decision_making_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces logical thinking and strengthens this trait
      positive: 1.2,
      # Baseline where rational detachment remains stable
      neutral: 1.0,
      # Negative interactions may challenge emotional control but this trait reduces the impact
      negative: 0.8,
      # During conflicts, rational detachment helps maintain clarity but can be stressed
      conflict: 0.7
    },
    emotional_environment: %{
      # Supportive environments enhance emotional resilience and rational thinking
      supportive: 1.3,
      # Tense environments put pressure on maintaining detachment
      tense: 0.9,
      # Chaos challenges the ability to stay rational and detached
      chaotic: 0.7,
      # Calm environments promote stable rational detachment
      calm: 1.1
    },
    decision_making: %{
      # Analytical decision-making strengthens rational detachment
      analytical: 1.4,
      # Impulsive decisions weaken rational detachment
      impulsive: 0.6,
      # Collaborative environments support rational analysis
      collaborative: 1.2,
      # Isolation might decrease the effectiveness of rational detachment
      isolated: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rational_detachment,
    # Reflects a strong baseline intensity for maintaining objectivity
    base_strength: 70,
    description: """
    Rational detachment is the cognitive ability to remain objective and emotionally neutral, focusing on facts and logic.
    It influences behaviors such as unbiased evaluation of scenarios, calm conflict resolution, and logical decision-making.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.AdaptiveFlexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.EmotionalImpulsivity,
      PrismaticTraits.Cognitive.AnxiousReactivity,
      PrismaticTraits.Cognitive.SubjectiveBias,
      PrismaticTraits.Cognitive.IntuitiveDecisionMaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_analysis,
      :emotional_resilience,
      :unbiased_evaluation,
      :calm_conflict_resolution,
      :decision_making_clarity
    ],
    prompt_instructions: """
    Express rational_detachment through a focus on logical analysis and emotional neutrality.

    Specifically:
    - Maintain a calm and measured tone
    - Use precise and factual language
    - Present multiple perspectives objectively
    - Minimize emotional expression to focus on logic
    - Approach interactions with clarity and composure
    """,
    state: [
      logical_analysis: 0.8,
      emotional_resilience: 0.75,
      unbiased_evaluation: 0.85,
      calm_conflict_resolution: 0.8,
      decision_making_clarity: 0.78
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RationalDetachment{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.RationalDetachment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RationalDetachment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance logical analysis and emotional resilience
    %__MODULE__{
      state
      | logical_analysis: min(1.0, state.logical_analysis + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge calm conflict resolution and decision-making clarity
    %__MODULE__{
      state
      | calm_conflict_resolution: max(0.2, state.calm_conflict_resolution - 0.15),
        decision_making_clarity: max(0.2, state.decision_making_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :analytical_task}) do
    # Analytical tasks reinforce logical analysis and unbiased evaluation
    %__MODULE__{
      state
      | logical_analysis: min(1.0, state.logical_analysis + 0.15),
        unbiased_evaluation: min(1.0, state.unbiased_evaluation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_environment}) do
    # Stressful environments test emotional resilience and logical analysis
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.1),
        logical_analysis: max(0.2, state.logical_analysis - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RationalDetachment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RationalDetachment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_analysis = Map.get(state, :logical_analysis, 0.7)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.7)

    """
    Express rational_detachment by focusing on logical analysis and emotional neutrality.

    Specifically:
    - Maintain a calm and measured tone
    - Use precise and factual language
    - Present multiple perspectives objectively
    - Minimize emotional expression to focus on logic
    - Approach interactions with clarity and composure
    """
  end
end

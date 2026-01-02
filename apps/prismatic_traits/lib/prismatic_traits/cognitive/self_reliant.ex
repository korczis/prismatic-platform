defmodule PrismaticTraits.Cognitive.SelfReliant do
  @moduledoc """
  Self-reliant trait implementation representing an individual's capacity to depend on themselves for problem-solving and decision-making.

  This trait reflects a tendency toward independence and resilience and influences behaviors such as initiative-taking, confidence in personal judgment, and minimal reliance on others for guidance.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `initiative` - Initiative (0.0 to 1.0)
  - `confidence` - Confidence (0.0 to 1.0)
  - `independence` - Independence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          initiative: float(),
          confidence: float(),
          independence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces confidence and supports self-reliance.
      positive: 1.2,
      # Baseline level interaction has no significant effect.
      neutral: 1.0,
      # Negative interactions can slightly diminish self-reliance, causing doubt.
      negative: 0.8,
      # Conflict situations challenge self-reliance, potentially causing a reevaluation of self-judgment.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks enhance confidence in self-reliance.
      simple: 1.1,
      # Moderate tasks maintain a baseline self-reliance.
      moderate: 1.0,
      # Complex tasks can test self-reliance, requiring deeper introspection.
      complex: 0.9,
      # Overwhelming tasks may significantly challenge self-reliance.
      overwhelming: 0.7
    },
    support_availability: %{
      # Excessive support can reduce the need for self-reliance.
      abundant: 0.9,
      # Balanced support maintains baseline self-reliance.
      moderate: 1.0,
      # Scarcity of support enhances the need for self-reliance.
      scarce: 1.2,
      # Absence of support greatly increases self-reliance.
      absent: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_reliant,
    base_strength: 70,
    description: """
    The Self-reliant trait represents a strong sense of independence and confidence in one's own abilities. 
    Individuals with this trait tend to prefer making decisions independently and trust their own judgment. 
    This trait influences behaviors such as initiative-taking, perseverance in the face of challenges, and minimal reliance on external validation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Emotional.SelfConfidence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Dependency,
      PrismaticTraits.Cognitive.Conformity,
      PrismaticTraits.Emotional.Insecurity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :initiative,
      :confidence,
      :independence
    ],
    prompt_instructions: """
    Express self-reliance by demonstrating confidence in personal abilities and judgments.

    Specifically:
    - Use assertive and clear language to convey decisions
    - Emphasize personal initiative and accountability
    - Frame challenges as opportunities for growth
    - Balance emotional expression with logical reasoning
    - Approach interactions with a collaborative yet independent mindset
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      initiative: 0.85,
      confidence: 0.8,
      independence: 0.9
    ]

  @impl true
@doc """
Handles the receive_positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfReliant{}
    iex> event = %{type: :receive_positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SelfReliant.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfReliant)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_positive_feedback}) do

    # Positive feedback reinforces confidence and validates self-reliance.
    %__MODULE__{
      state
      | confidence: min(1.0, state.confidence + 0.15),
        independence: min(1.0, state.independence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_failure}) do
    # Facing failure can temporarily diminish confidence but often strengthens long-term resilience.
    %__MODULE__{
      state
      | confidence: max(0.5, state.confidence - 0.2),
        initiative: max(0.5, state.initiative - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deal_with_conflict}) do
    # Conflict situations test self-reliance, potentially affecting decision-making and problem-solving abilities.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.15),
        problem_solving: max(0.6, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_complex_task}) do
    # Encountering a complex task challenges problem-solving but can enhance initiative if overcome.
    %__MODULE__{
      state
      | problem_solving: max(0.7, state.problem_solving - 0.1),
        initiative: min(1.0, state.initiative + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfReliant.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfReliant.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    confidence = Map.get(state, :confidence, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)

    """
    Demonstrate self-reliance by expressing confidence in your decisions and abilities.

    Specifically:
    - Use assertive language to reinforce confidence (current level: #{confidence})
    - Trust personal judgment even in ambiguous situations
    - Highlight independent decision-making skills (current level: #{decision_making})
    - Maintain a steady balance between logical reasoning and emotional expression
    """
  end
end

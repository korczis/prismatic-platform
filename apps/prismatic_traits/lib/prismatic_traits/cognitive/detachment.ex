defmodule PrismaticTraits.Cognitive.Detachment do
  @moduledoc """
  Detachment trait implementation representing the ability to remain emotionally uninvolved and maintain objectivity.

  This trait reflects a tendency toward emotional neutrality and influences decision-making processes, allowing for unbiased judgments and clear, logical thinking.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_neutrality` - Emotional neutrality (0.0 to 1.0)
  - `objective_decision_making` - Objective decision making (0.0 to 1.0)
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `unbiased_communication` - Unbiased communication (0.0 to 1.0)
  - `clear_thinking` - Clear thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_neutrality: float(),
          objective_decision_making: float(),
          logical_analysis: float(),
          unbiased_communication: float(),
          clear_thinking: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the ability to remain objective by reinforcing confidence in unbiased assessments.
      positive: 1.2,
      # Neutral interactions have no significant effect, maintaining the baseline detachment level.
      neutral: 1.0,
      # Negative interactions may slightly diminish objectivity as emotions try to seep through.
      negative: 0.8,
      # During conflict, maintaining detachment becomes challenging, reducing the ability to stay objective.
      conflict: 0.7
    },
    emotional_environment: %{
      # A calm environment enhances detachment by reducing emotional stimuli.
      calm: 1.3,
      # Tension can slightly lower detachment as it introduces emotional distractions.
      tense: 0.9,
      # Chaotic environments significantly challenge the ability to remain detached.
      chaotic: 0.6,
      # Supportive environments can enhance detachment by providing reassurance and stability.
      supportive: 1.1
    },
    task_nature: %{
      # Tasks requiring analysis promote detachment by focusing the mind on logic and facts.
      analytical: 1.4,
      # Creative tasks maintain baseline detachment as they involve both logic and emotion.
      creative: 1.0,
      # Tasks that rely on emotional engagement can reduce detachment.
      emotional: 0.7,
      # Routine tasks can enhance detachment due to their predictable nature.
      routine: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detachment,
    base_strength: 70,
    description: """
    Detachment represents an individual's capacity to maintain objectivity and emotional neutrality.
    This trait influences the ability to make unbiased decisions, approach situations logically, and communicate clearly without emotional bias.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Objectivity,
      PrismaticTraits.Cognitive.LogicalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.EmotionalExpression,
      PrismaticTraits.Cognitive.Intuition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :objective_decision_making,
      :logical_analysis,
      :unbiased_communication,
      :emotional_neutrality,
      :clear_thinking
    ],
    prompt_instructions: """
    Express detachment by adopting a neutral and objective tone.

    Specifically:
    - Maintain clarity and precision in language
    - Use formal and concise word choice
    - Present perspectives without personal bias
    - Keep emotional expressions minimal
    - Approach interactions with calm and collected demeanor
    """,
    state: [
      emotional_neutrality: 0.8,
      objective_decision_making: 0.75,
      logical_analysis: 0.85,
      unbiased_communication: 0.8,
      clear_thinking: 0.9
    ]

  @impl true
  @doc """
  Handles the positive_interaction event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Detachment{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Detachment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Detachment)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Detachment.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Detachment.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    emotional_neutrality = Map.get(state, :emotional_neutrality, 0.8)
    _objective_decision_making = Map.get(state, :objective_decision_making, 0.75)
    _logical_analysis = Map.get(state, :logical_analysis, 0.85)
    _unbiased_communication = Map.get(state, :unbiased_communication, 0.8)
    clear_thinking = Map.get(state, :clear_thinking, 0.9)

    """
    Express detachment by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

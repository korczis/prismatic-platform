defmodule PrismaticTraits.Cognitive.OrderlyThinking do
  @moduledoc """
  Orderly_thinking trait implementation representing a structured and systematic approach to processing information.

  This trait reflects a tendency toward organized thinking, prioritization, and influences problem-solving and decision-making behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `systematic_planning` - Systematic planning (0.0 to 1.0)
  - `prioritization_skill` - Prioritization skill (0.0 to 1.0)
  - `detail_orientation` - Detail orientation (0.0 to 1.0)
  - `sequential_thinking` - Sequential thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          systematic_planning: float(),
          prioritization_skill: float(),
          detail_orientation: float(),
          sequential_thinking: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the structured approach, enhancing focus and clarity.
      positive: 1.2,
      # Baseline interaction without significant influence on the orderly thinking process.
      neutral: 1.0,
      # Negative interactions can disrupt the structured thought process, reducing clarity.
      negative: 0.8,
      # During conflict, orderly thinking may become rigid, struggling to adapt flexibly.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enhance the trait's efficiency in organizing and completing tasks.
      simple: 1.1,
      # Moderate complexity maintains baseline orderly thinking capabilities.
      moderate: 1.0,
      # Complex tasks may challenge orderly thinking, requiring more effort to maintain clarity.
      complex: 0.9,
      # Chaotic tasks can overwhelm and disrupt the structured thought process.
      chaotic: 0.75
    },
    environment: %{
      # A quiet environment significantly boosts the ability to think systematically and clearly.
      quiet: 1.3,
      # A busy environment maintains the baseline orderly thinking ability.
      busy: 1.0,
      # Distracting environments can hinder the ability to maintain structured thoughts.
      distracting: 0.85,
      # Stressful environments greatly challenge the capacity for orderly thinking.
      stressful: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :orderly_thinking,
    # An appropriate value reflecting a strong baseline intensity for structured thinking
    base_strength: 70,
    description: """
    Orderly Thinking represents an individual's ability to process information in a structured and logical manner.
    It influences behaviors such as prioritization, systematic problem-solving, and methodical decision-making.
    Individuals with this trait typically communicate in a clear, organized way, focusing on logical progression.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Discipline
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DisorganizedThinking,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :systematic_planning,
      :prioritization_skill,
      :detail_orientation,
      :sequential_thinking
    ],
    prompt_instructions: """
    Express orderly_thinking with clarity and precision.

    Specifically:
    - Use precise, structured language that conveys order and organization
    - Frame thoughts from a logical, sequential perspective
    - Emphasize rational analysis and systematic evaluation
    - Maintain a calm, composed emotional expression
    - Approach interactions in an organized and methodical manner
    """,
    state: [
      logical_reasoning: 0.8,
      systematic_planning: 0.75,
      prioritization_skill: 0.85,
      detail_orientation: 0.7,
      sequential_thinking: 0.8
    ]

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.OrderlyThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.OrderlyThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OrderlyThinking)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.OrderlyThinking.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.OrderlyThinking.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)
    systematic_planning = Map.get(state, :systematic_planning, 0.75)

    """
    Express orderly_thinking by organizing your thoughts in a structured manner.

    Specifically:
    - Ensure your language reflects structured, logical reasoning, with a focus on clarity
    - Highlight systematic planning and organization in your approach
    - Maintain a calm demeanor, even when discussing complex topics
    - Use precise language to convey detailed and well-ordered thoughts
    - Approach interactions with a methodical and systematic mindset
    """
  end
end

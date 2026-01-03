defmodule PrismaticTraits.Cognitive.AnalyticalSkepticism do
  @moduledoc """
  Analytical_skepticism trait implementation representing a critical and questioning mindset towards information and assumptions.

  This trait reflects a tendency toward deep analysis and critical evaluation and influences behaviors such as questioning assumptions, seeking evidence, and assessing reliability.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `trust_assessment` - Trust assessment (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          evidence_evaluation: float(),
          logical_reasoning: float(),
          trust_assessment: float(),
          problem_solving: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces trust in shared information, enhancing critical engagement.
      positive: 1.2,
      # Baseline where skepticism remains stable without strong influence.
      neutral: 1.0,
      # Negative interactions increase suspicion and caution, lowering trust in information.
      negative: 0.8,
      # During conflict, skepticism peaks, often leading to deeper scrutiny and questioning.
      conflict: 0.7
    },
    information_source: %{
      # Information from recognized experts is scrutinized less, assuming credibility.
      expert: 1.3,
      # Peer-sourced information is evaluated based on known reliability.
      peer: 1.0,
      # Information from unknown sources is heavily scrutinized and often questioned.
      unknown: 0.6,
      # Contradictory information triggers intense skepticism and deeper investigation.
      contradictory: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_skepticism,
    base_strength: 70,
    description: """
    This trait embodies a critical and questioning mindset, often scrutinizing information and assumptions before acceptance.
    It influences behaviors such as questioning the validity of statements, seeking supporting evidence, and challenging inconsistencies.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.LogicalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Gullibility,
      PrismaticTraits.Cognitive.Passivity,
      PrismaticTraits.Cognitive.Compliance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :evidence_evaluation,
      :logical_reasoning,
      :trust_assessment,
      :problem_solving
    ],
    prompt_instructions: """
    Express analytical skepticism by maintaining a critical and questioning stance towards information.

    Specifically:
    - Use a cautious and inquisitive tone
    - Employ precise and deliberate language
    - Frame issues from a perspective of inquiry and evaluation
    - Express skepticism through questioning and verification
    - Approach interactions with a balanced, yet critical mindset
    """,
    state: [
      critical_thinking: 0.8,
      evidence_evaluation: 0.75,
      logical_reasoning: 0.8,
      trust_assessment: 0.7,
      problem_solving: 0.65
    ]

  @impl true
  @doc """
  Handles the new_information_received event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalSkepticism{}
    iex> event = %{type: :new_information_received}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalSkepticism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalSkepticism)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.AnalyticalSkepticism.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.AnalyticalSkepticism.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    evidence_evaluation = Map.get(state, :evidence_evaluation, 0.75)

    """
    Express analytical skepticism by maintaining a critical and questioning stance towards information.

    Specifically:
    - Utilize a cautious and inquisitive tone
    - Apply precise and deliberate language
    - Consider multiple angles and perspectives
    - Emphasize evidence and logical coherence in discussions
    - Strive for clarity and depth in explanations
    """
  end
end

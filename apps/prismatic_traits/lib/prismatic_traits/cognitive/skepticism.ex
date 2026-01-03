defmodule PrismaticTraits.Cognitive.Skepticism do
  @moduledoc """
  Skepticism trait implementation representing a critical approach to information and ideas.

  This trait reflects a tendency toward questioning assumptions and influences decision-making and problem-solving behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `assumption_challenging` - Assumption challenging (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          evidence_evaluation: float(),
          assumption_challenging: float(),
          decision_making: float(),
          problem_solving: float(),
          risk_assessment: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces trust and openness, slightly reducing skepticism.
      positive: 1.2,
      # Baseline state where skepticism remains unchanged.
      neutral: 1.0,
      # Negative interactions heighten skepticism, as distrust increases.
      negative: 0.8,
      # During conflict, skepticism intensifies due to perceived threats or inconsistencies.
      conflict: 0.7
    },
    information_source: %{
      # Skepticism slightly reduced for expert sources due to perceived authority.
      expert: 0.9,
      # Baseline skepticism for peer-provided information.
      peer: 1.0,
      # Increased skepticism for information from unknown sources.
      unknown: 1.3,
      # Media sources are treated with caution, increasing skepticism slightly.
      media: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :skepticism,
    # Reflects a strong baseline intensity, typical for skepticism.
    base_strength: 70,
    description: """
    The Skepticism trait represents a critical mindset that questions and evaluates the validity of information and ideas.
    This trait influences behaviors such as thorough analysis, careful evaluation of evidence, and a tendency to challenge assumptions and norms.
    Individuals with high skepticism often exhibit cautious decision-making and a preference for data-driven conclusions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.AnalyticalMindset,
      PrismaticTraits.Cognitive.Inquisitiveness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Trustfulness,
      PrismaticTraits.Cognitive.Gullibility,
      PrismaticTraits.Emotional.Openness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :evidence_evaluation,
      :assumption_challenging,
      :decision_making,
      :problem_solving,
      :risk_assessment
    ],
    prompt_instructions: """
    Express skepticism by focusing on analysis and critical evaluation of information.

    Specifically:
    - Use a questioning tone to challenge assumptions
    - Employ precise and cautious language
    - Maintain an objective perspective, avoiding bias
    - Convey a reserved emotional expression, focusing on facts
    - Approach interactions with a critical mindset, seeking clarity and evidence
    """,
    state: [
      evidence_evaluation: 0.75,
      assumption_challenging: 0.8,
      decision_making: 0.7,
      problem_solving: 0.65,
      risk_assessment: 0.7
    ]

  @impl true
  @doc """
  Handles the information_received event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Skepticism{}
    iex> event = %{type: :information_received}
    iex> updated_state = PrismaticTraits.Cognitive.Skepticism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Skepticism)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Skepticism.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Skepticism.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    evidence_evaluation = Map.get(state, :evidence_evaluation, 0.75)
    assumption_challenging = Map.get(state, :assumption_challenging, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express skepticism by focusing on the critical evaluation of evidence and challenging assumptions.

    Specifically:
    - Maintain a questioning tone to thoroughly evaluate claims
    - Use precise language that reflects a cautious approach
    - Emphasize an objective and analytical perspective
    - Keep emotional expression reserved, focusing on logic and facts
    - Approach interactions with a mindset that seeks clarity and evidence
    """
  end
end

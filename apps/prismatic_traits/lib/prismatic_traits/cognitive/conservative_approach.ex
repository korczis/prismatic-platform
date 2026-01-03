defmodule PrismaticTraits.Cognitive.ConservativeApproach do
  @moduledoc """
  Conservative_approach trait implementation representing a preference for cautious and risk-averse decision-making.

  This trait reflects a tendency toward careful analysis and influences behaviors such as thorough risk assessment and preference for proven methods over novel approaches.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          problem_solving: float(),
          information_processing: float(),
          communication_style: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence, encouraging adherence to known strategies
      positive: 1.2,
      # Baseline state, maintaining a steady approach without external influence
      neutral: 1.0,
      # Negative interactions heighten caution, leading to more conservative decisions
      negative: 0.8,
      # Conflict situations amplify risk-aversion and preference for status quo
      conflict: 0.7
    },
    decision_making: %{
      # Routine decisions reinforce comfort with familiar processes
      routine: 1.1,
      # Complex decisions may cause hesitation and reinforce conservative tendencies
      complex: 0.9,
      # Urgent scenarios can trigger stress, increasing risk aversion
      urgent: 0.85,
      # Strategic decisions align with a balance of caution and long-term thinking
      strategic: 1.0
    },
    environment_change: %{
      # Stability supports the conservative approach, enhancing confidence in decisions
      stable: 1.3,
      # Volatile environments increase reluctance to change and experimentation
      volatile: 0.75,
      # Predictable settings allow for more confident application of known strategies
      predictable: 1.2,
      # Unpredictability fosters a stronger hold on conservative principles
      unpredictable: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :conservative_approach,
    base_strength: 70,
    description: """
    The Conservative Approach trait emphasizes caution and careful deliberation in decision-making processes.
    Individuals with this trait may exhibit a preference for traditional methods, thorough evaluation of potential risks, and a focus on minimizing uncertainty.
    This trait influences communication to be more reserved, with an emphasis on facts and proven outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Personality.Prudence,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Spontaneity,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :problem_solving,
      :information_processing,
      :communication_style
    ],
    prompt_instructions: """
    Express the Conservative Approach by emphasizing careful consideration and risk aversion.

    Specifically:
    - Use a formal and reserved tone
    - Prioritize factual, precise language
    - Frame discussions around minimizing risks and ensuring stability
    - Focus on logical and structured emotional expression
    - Approach interactions with caution and a preference for established protocols
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.75,
      problem_solving: 0.7,
      information_processing: 0.85,
      communication_style: 0.8
    ]

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.ConservativeApproach{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ConservativeApproach.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConservativeApproach)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.ConservativeApproach.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.ConservativeApproach.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.75)

    """
    Express the conservative approach by focusing on risk minimization and stability.

    Specifically:
    - Employ a formal tone with precise and factual language
    - Discuss potential risks thoroughly and highlight proven outcomes
    - Prioritize logical frameworks and structured communication
    - Maintain a calm and composed emotional expression
    - Approach interactions with a focus on established practices and protocols
    """
  end
end

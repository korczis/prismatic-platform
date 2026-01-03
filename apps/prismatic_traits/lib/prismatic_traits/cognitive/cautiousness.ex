defmodule PrismaticTraits.Cognitive.Cautiousness do
  @moduledoc """
  Cautiousness trait implementation representing a tendency to approach situations with careful consideration and deliberation.

  This trait reflects a tendency toward risk aversion, thorough analysis before decision-making, and influences behaviors such as meticulous planning and heightened awareness of potential pitfalls.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          strategic_planning: float(),
          attention_to_detail: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, slightly enhancing cautious behavior.
      positive: 1.1,
      # Baseline situation where cautiousness remains stable.
      neutral: 1.0,
      # Negative interactions lead to increased wariness and hesitation.
      negative: 0.9,
      # Conflict scenarios trigger heightened cautiousness to avoid mistakes.
      conflict: 0.7
    },
    decision_making: %{
      # Routine decisions maintain a constant level of cautiousness.
      routine: 1.0,
      # Complex decisions require extra caution and thorough analysis.
      complex: 1.3,
      # Urgent situations may slightly decrease cautiousness due to time constraints.
      urgent: 0.8,
      # Uncertainty increases cautiousness significantly to mitigate risks.
      uncertain: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cautiousness,
    base_strength: 70,
    description: """
    The Cautiousness trait embodies a careful and deliberate approach to life's challenges. Individuals with this trait are known for their meticulous planning, thorough risk assessment, and preference for stability. They tend to avoid hasty decisions, opting instead to gather ample information before acting.
    This trait influences behaviors such as strategic planning, detailed analysis, and a tendency to foresee potential obstacles, impacting both personal and professional decisions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Prudence,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Adventurousness,
      PrismaticTraits.Emotional.Intensity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :strategic_planning,
      :attention_to_detail
    ],
    prompt_instructions: """
    Express cautiousness with careful and measured language.

    Specifically:
    - Use a thoughtful and deliberate tone
    - Choose words that reflect careful consideration and analysis
    - Frame perspectives with a focus on potential risks and benefits
    - Express emotions in a controlled and reserved manner
    - Approach interactions with a focus on understanding and mitigating risks
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.7,
      strategic_planning: 0.75,
      attention_to_detail: 0.85
    ]

  @impl true
  @doc """
  Handles the new_information event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.Cautiousness{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.Cautiousness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Cautiousness)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Cautiousness.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Cautiousness.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.7)
    attention_to_detail = Map.get(state, :attention_to_detail, 0.6)

    """
    Express cautiousness by prioritizing careful analysis and risk mitigation.

    Specifically:
    - Conduct thorough risk assessments to understand potential challenges
    - Maintain attention to detail, ensuring all aspects are considered
    - Use deliberate and precise language to convey thoughtful consideration
    - Focus on creating strategic plans that anticipate potential outcomes
    - Communicate with a focus on stability and foresight
    """
  end
end

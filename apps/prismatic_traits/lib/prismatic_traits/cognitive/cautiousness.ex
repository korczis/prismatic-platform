defmodule PrismaticTraits.Cognitive.Cautiousness do
  @moduledoc """
  Cautiousness trait implementation representing a tendency to approach situations with careful consideration and deliberation.

  This trait reflects a tendency toward risk aversion, thorough analysis before decision-making, and influences behaviors such as meticulous planning and heightened awareness of potential pitfalls.
  """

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
  def handle_event(state, %{type: :new_information}) do
    # Receiving new information increases cautiousness as it provides more data for analysis.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.05)
    }
  end

  def handle_event(state, %{type: :unexpected_event}) do
    # An unexpected event may disrupt cautiousness by introducing elements of surprise and uncertainty.
    %__MODULE__{
      state
      | risk_assessment: max(0.3, state.risk_assessment - 0.2),
        attention_to_detail: max(0.4, state.attention_to_detail - 0.1)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks allow cautiousness to remain stable as they are predictable and familiar.
    state
  end

  def handle_event(state, %{type: :high_pressure_situation}) do
    # High-pressure situations may reduce cautiousness due to the need for quick decision-making.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.15),
        strategic_planning: max(0.5, state.strategic_planning - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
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

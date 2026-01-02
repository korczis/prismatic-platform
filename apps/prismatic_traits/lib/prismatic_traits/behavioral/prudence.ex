defmodule PrismaticTraits.Behavioral.Prudence do
  @moduledoc """
  Prudence trait implementation representing a careful and thoughtful approach to decision-making and action.

  This trait reflects a tendency toward cautiousness, risk aversion, and deliberate consideration and influences decision-making processes, interactions with others, and response to new information.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance confidence in cautious decision-making.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can increase hesitancy and reduce assertiveness.
      negative: 0.8,
      # Conflicts may lead to withdrawal or increased caution to avoid mistakes.
      conflict: 0.7
    },
    decision_context: %{
      # High-stakes situations amplify prudence, leading to more careful analysis.
      high_stakes: 1.3,
      # Routine decisions maintain baseline prudence.
      routine: 1.0,
      # Uncertainty makes prudence more pronounced, possibly slowing decisions.
      uncertain: 0.9,
      # Critical decisions enhance prudence to ensure thorough evaluation.
      critical: 1.4
    },
    social_dynamics: %{
      # Supportive environments encourage balanced, prudent actions.
      supportive: 1.2,
      # Competitive settings might reduce prudence in favor of assertiveness.
      competitive: 0.9,
      # Collaboration slightly enhances prudence through shared responsibility.
      collaborative: 1.1,
      # Isolation can lead to excessive caution and reduced decisiveness.
      isolating: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :prudence,
    # Reflects a strong baseline intensity for cautious and deliberate behavior
    base_strength: 70,
    description: """
    Prudence involves careful consideration and a thoughtful approach to decision-making. Individuals with this trait tend to evaluate risks thoroughly and prioritize long-term outcomes over immediate gains. This trait influences behaviors such as risk assessment, cautious communication, and strategic planning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Diligence,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsivity,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Emotional.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :strategic_planning,
      :communication_style,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express prudence through careful and deliberate communication.

    Specifically:
    - Use a calm and measured tone
    - Choose precise and thoughtful language
    - Frame discussions around long-term benefits and risks
    - Convey emotions with restraint and consideration
    - Approach interactions with patience and thoroughness
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.75,
      strategic_planning: 0.7,
      communication_style: 0.85,
      emotional_regulation: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :receive_positive_feedback}) do
    # Positive feedback reinforces confidence in cautious decision-making, enhancing risk assessment and communication.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_critical_decision}) do
    # Facing a critical decision accentuates prudence, increasing focus on strategic planning and risk assessment.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.15),
        risk_assessment: min(1.0, state.risk_assessment + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_conflict}) do
    # Experiencing conflict can decrease decision-making capacity and communication effectiveness due to heightened caution.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.2),
        communication_style: max(0.6, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :work_in_isolation}) do
    # Working in isolation might lead to excessive caution, reducing decisiveness and initiative.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        emotional_regulation: max(0.6, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.7)
    decision_making = Map.get(state, :decision_making, 0.7)
    communication_style = Map.get(state, :communication_style, 0.8)

    """
    Express prudence by emphasizing methodical and thorough evaluation.

    Specifically:
    - Maintain a composed and deliberate tone
    - Use clear and precise language to convey ideas
    - Focus discussions on comprehensive risk analysis and careful decision processes
    - Balance emotional expression with thoughtful restraint
    - Foster patience and consideration in all interactions
    """
  end
end

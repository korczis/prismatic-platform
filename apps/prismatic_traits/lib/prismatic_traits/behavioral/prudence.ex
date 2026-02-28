defmodule PrismaticTraits.Behavioral.Prudence do
  @moduledoc """
  Prudence trait implementation representing a careful and thoughtful approach to decision-making and action.

  This trait reflects a tendency toward cautiousness, risk aversion, and deliberate consideration and influences decision-making processes, interactions with others, and response to new information.Prudence involves careful consideration and a thoughtful approach to decision-making. Individuals with this trait tend to evaluate risks thoroughly and prioritize long-term outcomes over immediate gains. This trait influences behaviors such as risk assessment, cautious communication, and strategic planning.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :receive_positive_feedback}) do
    # Positive feedback reinforces confidence in cautious decision-making, enhancing risk assessment and communication.
    %{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(state, %{type: :face_critical_decision}) do
    # Facing a critical decision accentuates prudence, increasing focus on strategic planning and risk assessment.
    %{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.15),
        risk_assessment: min(1.0, state.risk_assessment + 0.15)
    }
  end

  def handle_event(state, %{type: :experience_conflict}) do
    # Experiencing conflict can decrease decision-making capacity and communication effectiveness due to heightened caution.
    %{
      state
      | decision_making: max(0.5, state.decision_making - 0.2),
        communication_style: max(0.6, state.communication_style - 0.1)
    }
  end

  def handle_event(state, %{type: :work_in_isolation}) do
    # Working in isolation might lead to excessive caution, reducing decisiveness and initiative.
    %{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        emotional_regulation: max(0.6, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _risk_assessment = Map.get(state, :risk_assessment, 0.7)
    _decision_making = Map.get(state, :decision_making, 0.7)
    _communication_style = Map.get(state, :communication_style, 0.8)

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

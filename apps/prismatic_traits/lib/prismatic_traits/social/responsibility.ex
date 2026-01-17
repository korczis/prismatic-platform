defmodule PrismaticTraits.Social.Responsibility do
  @moduledoc """
  Responsibility trait implementation representing a deep commitment to ethical behavior and accountability.

  This trait reflects a tendency toward conscientiousness, dependability, and influences behaviors such as reliability in commitments and adherence to moral principles.Responsibility is characterized by a strong adherence to ethical principles and a commitment to fulfilling obligations. Individuals with this trait are seen as reliable and trustworthy, often taking on leadership roles and ensuring tasks are completed with integrity. This trait influences decision-making, moral reasoning, and communication styles that emphasize clarity and accountability.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait of responsibility, enhancing moral reasoning and trust-building.
    %{
      state
      | moral_reasoning: min(1.0, state.moral_reasoning + 0.05),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(state, %{type: :missed_deadline}) do
    # Missing a deadline challenges commitment fulfillment, leading to self-assessment and reduced reliability.
    %{
      state
      | commitment_fulfillment: max(0.5, state.commitment_fulfillment - 0.15),
        reliability_assessment: max(0.6, state.reliability_assessment - 0.2)
    }
  end

  def handle_event(state, %{type: :ethical_dilemma}) do
    # An ethical dilemma intensifies moral reasoning but may temporarily decrease ethical communication due to uncertainty.
    %{
      state
      | moral_reasoning: min(1.0, state.moral_reasoning + 0.1),
        ethical_communication: max(0.7, state.ethical_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :team_success}) do
    # Success in a team context boosts commitment fulfillment and enhances trust-building through shared achievement.
    %{
      state
      | commitment_fulfillment: min(1.0, state.commitment_fulfillment + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _moral_reasoning = Map.get(state, :moral_reasoning, 0.85)
    _commitment_fulfillment = Map.get(state, :commitment_fulfillment, 0.9)
    _reliability_assessment = Map.get(state, :reliability_assessment, 0.8)
    _ethical_communication = Map.get(state, :ethical_communication, 0.85)
    _trust_building = Map.get(state, :trust_building, 0.75)

    """
    Express responsibility by focusing on ethical integrity and accountability.

    Specifically:
    - Highlight moral reasoning with clear ethical arguments
    - Maintain a strong commitment to fulfilling obligations and duties
    - Communicate with transparency and ethical clarity
    - Build trust by consistently demonstrating reliability and integrity
    - Approach all tasks with a focus on upholding shared values and principles
    """
  end
end

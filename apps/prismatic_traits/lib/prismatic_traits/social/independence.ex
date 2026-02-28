defmodule PrismaticTraits.Social.Independence do
  @moduledoc """
  Independence trait implementation representing a strong desire for autonomy and self-reliance.

  This trait reflects a tendency toward self-directed behavior and influences decision-making, problem-solving, and communication styles with a focus on personal agency and minimizing external dependencies.The Independence trait embodies a preference for self-governance and minimal reliance on others. Individuals with this trait are inclined to prefer making their own decisions, taking initiative, and valuing personal freedom. This trait influences behaviors such as proactive problem-solving, assertive communication, and a preference for tasks that allow for individual autonomy.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the individual's belief in their decision-making abilities and autonomy.
    %{
      state
      | decision_making_autonomy: min(1.0, state.decision_making_autonomy + 0.15),
        self_expression_clarity: min(1.0, state.self_expression_clarity + 0.1)
    }
  end

  def handle_event(state, %{type: :restrictive_environment}) do
    # A restrictive environment can suppress independence, making the individual feel constrained.
    %{
      state
      | decision_making_autonomy: max(0.2, state.decision_making_autonomy - 0.2),
        risk_assessment_independence: max(0.2, state.risk_assessment_independence - 0.15)
    }
  end

  def handle_event(state, %{type: :collaborative_opportunity}) do
    # Collaborative opportunities that allow for individual contribution can enhance independence.
    %{
      state
      | self_expression_clarity: min(1.0, state.self_expression_clarity + 0.1),
        conflict_resolution_self_reliance:
          min(1.0, state.conflict_resolution_self_reliance + 0.05)
    }
  end

  def handle_event(state, %{type: :imposed_decision}) do
    # Imposed decisions can lead to frustration and a reduction in perceived autonomy.
    %{
      state
      | decision_making_autonomy: max(0.2, state.decision_making_autonomy - 0.25),
        conflict_resolution_self_reliance: max(0.2, state.conflict_resolution_self_reliance - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _decision_making_autonomy = Map.get(state, :decision_making_autonomy, 0.7)
    _self_expression_clarity = Map.get(state, :self_expression_clarity, 0.7)

    """
    Express independence by highlighting personal agency and self-direction.

    Specifically:
    - Maintain a tone of confidence and self-assurance
    - Use language that underscores autonomy and personal choice
    - Frame perspectives around self-reliance and independent thought
    - Communicate emotions with balance and measured control
    - Approach interactions with a focus on self-set goals and personal boundaries
    """
  end
end

defmodule PrismaticTraits.Social.Optimism do
  @moduledoc """
  Optimism trait implementation representing a hopeful and positive outlook on life.

  This trait reflects a tendency toward positive expectations and influences how individuals perceive challenges, setbacks, and opportunities.Optimism embodies a hopeful and positive outlook, characterized by an expectation of favorable outcomes and a focus on potential solutions over problems. It influences behaviors such as resilience in the face of adversity, a tendency to offer encouragement, and proactive engagement in opportunities.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces optimistic thinking, boosting the positive_outlook and solution_focus
    %{
      state
      | positive_outlook: min(1.0, state.positive_outlook + 0.1),
        solution_focus: min(1.0, state.solution_focus + 0.1)
    }
  end

  def handle_event(state, %{type: :setback_event}) do
    # A setback may test optimism, slightly reducing resilience and stress tolerance as challenges appear more significant
    %{
      state
      | resilience: max(0.6, state.resilience - 0.1),
        stress_tolerance: max(0.5, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance social support and positive outlook, reinforcing this trait's expression
    %{
      state
      | social_support: min(1.0, state.social_support + 0.15),
        positive_outlook: min(1.0, state.positive_outlook + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress}) do
    # High stress can challenge optimism, reducing solution focus and stress tolerance temporarily
    %{
      state
      | solution_focus: max(0.5, state.solution_focus - 0.15),
        stress_tolerance: max(0.4, state.stress_tolerance - 0.2)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    positive_outlook = Map.get(state, :positive_outlook, 0.8)
    # Not directly used
    _solution_focus = Map.get(state, :solution_focus, 0.8)
    resilience = Map.get(state, :resilience, 0.7)
    # Not directly used
    _social_support = Map.get(state, :social_support, 0.7)
    # Not directly used
    _stress_tolerance = Map.get(state, :stress_tolerance, 0.7)

    """
    Express optimism by maintaining a hopeful and constructive approach in all communications.

    Specifically:
    - Highlight solutions and positive outcomes, leveraging your high positive outlook of #{positive_outlook}
    - Demonstrate resilience of #{resilience}, emphasizing the ability to recover and adapt
    - Use language that inspires and motivates, ensuring a positive tone throughout interactions
    - Encourage others by focusing on opportunities and growth, even in challenging situations
    """
  end
end

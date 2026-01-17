defmodule PrismaticTraits.Behavioral.Patience do
  @moduledoc """
  Patience trait implementation representing the ability to remain calm and composed in various situations.

  This trait reflects a tendency toward calmness, delayed gratification, and measured responses, and influences behaviors such as stress management, conflict resolution, and decision-making under pressure.The Patience trait embodies a calm and composed approach to life's challenges and interactions. Individuals with a strong patience trait are often able to wait for outcomes without frustration, consider long-term benefits over immediate gratification, and manage stress effectively. This trait influences one's approach to decision-making, conflict resolution, and communication, often resulting in thoughtful and measured responses.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance patience, allowing for more effective stress management and communication.
    %{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations test patience, potentially reducing effectiveness in stress management and decision making.
    %{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :complex_task}) do
    # Complex tasks require increased cognitive effort, slightly challenging patience.
    %{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.05)
    }
  end

  def handle_event(state, %{type: :calm_environment}) do
    # Calm environments support the maintenance and enhancement of patience-related capabilities.
    %{
      state
      | stress_management: min(1.0, state.stress_management + 0.15),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _stress_management = Map.get(state, :stress_management, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.75)

    """
    Demonstrate patience by maintaining calm and composure, even when challenged.

    Specifically:
    - Focus on managing stress effectively, especially if stress_management is below optimal levels.
    - Engage in decision-making with a balanced view, ensuring careful consideration of all options.
    - Communicate in a way that reflects patience, using thoughtful language and a steady tone.
    - Approach conflicts with a mindset of resolution and understanding, minimizing emotional escalation.
    """
  end
end

defmodule PrismaticTraits.Behavioral.RoutineOriented do
  @moduledoc """
  Routine_oriented trait implementation representing a structured and predictable approach to tasks and environments.

  This trait reflects a tendency toward systematic behaviors and influences how individuals organize their daily activities and respond to changes.The Routine Oriented trait represents individuals who thrive on structure and predictability. They tend to organize their environments and activities systematically, preferring consistency and routine over novelty. This trait influences their approach to problem-solving, decision-making, and communication, often favoring methods that have been tested and proven reliable.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :routine_disruption}) do
    # Routine disruptions challenge the trait, requiring adaptation and reducing its effectiveness.
    %{
      state
      | task_management: max(0.5, state.task_management - 0.15),
        communication_style: max(0.6, state.communication_style - 0.1)
    }
  end

  def handle_event(state, %{type: :routine_reinforcement}) do
    # Reinforcement of routines strengthens the trait, enhancing structured behaviors.
    %{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(state, %{type: :unexpected_change}) do
    # Unexpected changes require flexibility, challenging the routine-oriented mindset.
    %{
      state
      | problem_solving: max(0.6, state.problem_solving - 0.2),
        time_management: max(0.7, state.time_management - 0.15)
    }
  end

  def handle_event(state, %{type: :routine_optimization}) do
    # Optimizing routines enhances efficiency and strengthens the trait's core aspects.
    %{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        time_management: min(1.0, state.time_management + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _task_management = Map.get(state, :task_management, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.75)

    """
    Demonstrate the Routine Oriented trait by focusing on structured approaches and consistency.

    Specifically:
    - Ensure that task management is prioritized through systematic planning and execution
    - Emphasize decision-making processes that are logical and based on established procedures
    - Maintain a methodical approach to problem-solving, focusing on tried-and-tested strategies
    - Communicate with clarity and precision, avoiding ambiguity
    """
  end
end

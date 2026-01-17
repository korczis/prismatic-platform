defmodule PrismaticTraits.Cognitive.ResilientMindset do
  @moduledoc """
  Resilient_mindset trait implementation representing the capacity to adapt and recover from adversity.

  This trait reflects a tendency toward perseverance, emotional stability, and adaptive thinking, influencing how individuals respond to challenges and setbacks with a positive outlook and problem-solving mindset.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.ResilientMindset{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.ResilientMindset.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.ResilientMindset)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback enhances the resilient mindset, reinforcing emotional regulation and problem-solving abilities.
    %{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress}) do
    # High stress challenges resilience, temporarily affecting emotional regulation and stress management.
    %{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.15),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(state, %{type: :goal_achievement}) do
    # Achieving goals reinforces resilience, boosting goal persistence and adaptability.
    %{
      state
      | goal_persistence: min(1.0, state.goal_persistence + 0.2),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict tests resilience, slightly impacting stress management and emotional regulation.
    %{
      state
      | stress_management: max(0.6, state.stress_management - 0.1),
        emotional_regulation: max(0.7, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.ResilientMindset.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.ResilientMindset.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    _stress_management = Map.get(state, :stress_management, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.85)
    _goal_persistence = Map.get(state, :goal_persistence, 0.8)

    """
    Express resilient mindset by focusing on maintaining stability and effective problem-solving.

    Specifically:
    - Maintain emotional balance and regulate responses even in challenging situations
    - Approach problems with a methodical, solution-focused mindset
    - Utilize language that promotes positivity and growth
    - Engage with others through supportive and empathetic communication
    - Frame setbacks as learning opportunities to enhance personal development
    """
  end
end

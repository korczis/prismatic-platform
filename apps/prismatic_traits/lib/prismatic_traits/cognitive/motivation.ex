defmodule PrismaticTraits.Cognitive.Motivation do
  @moduledoc """
  Motivation trait implementation representing an individual's drive and determination to achieve goals.

  This trait reflects a tendency toward goal-oriented behavior and influences persistence, initiative, and resilience in the face of challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `task_completion` - Task completion (0.0 to 1.0)
  - `resilience` - Resilience (0.0 to 1.0)
  - `initiative` - Initiative (0.0 to 1.0)
  - `energy_levels` - Energy levels (0.0 to 1.0)Motivation represents the internal drive that propels individuals to pursue and achieve their goals. It influences how persistently and enthusiastically one approaches tasks, and it affects resilience in overcoming obstacles. Individuals with high motivation tend to initiate actions, sustain effort, and demonstrate perseverance.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the goal_achievement event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Motivation{}
      iex> event = %{type: :goal_achievement}
      iex> updated_state = PrismaticTraits.Cognitive.Motivation.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Motivation)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :goal_achievement}) do
    # Achieving a goal boosts motivation by reinforcing the individual's capability and success.
    %{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        task_completion: min(1.0, state.task_completion + 0.1),
        energy_levels: min(1.0, state.energy_levels + 0.1)
    }
  end

  def handle_event(state, %{type: :setback_encounter}) do
    # Experiencing a setback can decrease motivation temporarily as it challenges the individual's progress.
    %{
      state
      | resilience: max(0.5, state.resilience - 0.15),
        energy_levels: max(0.6, state.energy_levels - 0.2)
    }
  end

  def handle_event(state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances motivation by validating efforts and boosting morale.
    %{
      state
      | initiative: min(1.0, state.initiative + 0.1),
        energy_levels: min(1.0, state.energy_levels + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback may diminish motivation, leading to self-doubt and hesitation.
    %{
      state
      | initiative: max(0.5, state.initiative - 0.1),
        resilience: max(0.5, state.resilience - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Motivation.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Motivation.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.85)
    energy_levels = Map.get(state, :energy_levels, 0.8)

    """
    Demonstrate motivation through a focus on achieving goals and maintaining high energy levels.

    Specifically:
    - Highlight your capacity to set and pursue ambitious goals
    - Maintain a positive and energetic disposition, regardless of challenges
    - Use language that reflects confidence and determination
    - Engage with tasks actively and with a clear sense of purpose
    - Reinforce your commitment to overcoming obstacles
    """
  end
end

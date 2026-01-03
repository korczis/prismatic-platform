defmodule PrismaticTraits.Cognitive.SustainedFocus do
  @moduledoc """
  Sustained_focus trait implementation representing the ability to maintain attention and concentration on tasks over extended periods.

  This trait reflects a tendency toward deep concentration, persistent attention, and influences goal-oriented behaviors and resistance to distraction.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `concentration_level` - Concentration level (0.0 to 1.0)
  - `distraction_resistance` - Distraction resistance (0.0 to 1.0)
  - `task_engagement` - Task engagement (0.0 to 1.0)
  - `detail_orientation` - Detail orientation (0.0 to 1.0)
  - `mental_endurance` - Mental endurance (0.0 to 1.0)The Sustained Focus trait represents an individual's capacity to concentrate on tasks for prolonged periods without succumbing to distractions. It influences behaviors such as meticulous attention to detail, persistent effort towards goals, and the ability to work efficiently in quiet or routine settings.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the focus_enhancing_task event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.SustainedFocus{}
      iex> event = %{type: :focus_enhancing_task}
      iex> updated_state = PrismaticTraits.Cognitive.SustainedFocus.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.SustainedFocus)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :focus_enhancing_task}) do
    # Engaging in a task that enhances focus increases concentration and task engagement.
    %{
      state
      | concentration_level: min(1.0, state.concentration_level + 0.1),
        task_engagement: min(1.0, state.task_engagement + 0.1)
    }
  end

  def handle_event(state, %{type: :disruptive_environment}) do
    # A disruptive environment reduces concentration and distraction resistance.
    %{
      state
      | concentration_level: max(0.5, state.concentration_level - 0.15),
        distraction_resistance: max(0.5, state.distraction_resistance - 0.1)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks maintain or slightly enhance focus by fostering a predictable environment.
    %{
      state
      | detail_orientation: min(1.0, state.detail_orientation + 0.05),
        mental_endurance: min(1.0, state.mental_endurance + 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations can significantly undermine focus by introducing stress and distractions.
    %{
      state
      | concentration_level: max(0.4, state.concentration_level - 0.2),
        mental_endurance: max(0.4, state.mental_endurance - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.SustainedFocus.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.SustainedFocus.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    concentration_level = Map.get(state, :concentration_level, 0.7)
    _distraction_resistance = Map.get(state, :distraction_resistance, 0.7)
    task_engagement = Map.get(state, :task_engagement, 0.7)
    _detail_orientation = Map.get(state, :detail_orientation, 0.7)
    mental_endurance = Map.get(state, :mental_endurance, 0.7)

    """
    Express sustained focus by emphasizing a commitment to long-term goals and precise thinking.

    Specifically:
    - Maintain a composed and methodical approach at all times
    - Use language that reflects deep engagement, especially when task engagement is high
    - Highlight the importance of consistency and persistence, drawing on mental endurance
    - Frame discussions with a focus on thorough understanding and comprehensive analysis
    - Communicate with clarity and confidence, ensuring that concentration is evident in speech
    """
  end
end

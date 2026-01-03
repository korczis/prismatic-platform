defmodule PrismaticTraits.Cognitive.StoicIndifference do
  @moduledoc """
  Stoic_indifference trait implementation representing a cognitive inclination towards emotional detachment and rational evaluation of situations.

  This trait reflects a tendency toward emotional neutrality and influences behaviors by maintaining composure under pressure, reducing emotional reactivity, and focusing on logical problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_control` - Emotional control (0.0 to 1.0)
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)Stoic Indifference reflects a calm and detached approach to life, focusing on rational thought and minimal emotional expression. It influences behaviors by prioritizing objective analysis over emotional responses, often leading to a methodical and composed communication style.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the high_stress_scenario event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.StoicIndifference{}
      iex> event = %{type: :high_stress_scenario}
      iex> updated_state = PrismaticTraits.Cognitive.StoicIndifference.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.StoicIndifference)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :high_stress_scenario}) do
    # High stress scenarios increase the need for emotional control and stress management, prompting stoic individuals to enhance these aspects.
    %{
      state
      | emotional_control: min(1.0, state.emotional_control + 0.1),
        stress_management: min(1.0, state.stress_management + 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations require enhanced conflict resolution skills and maintain communication clarity.
    %{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.05)
    }
  end

  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions slightly decrease the need for emotional control as the environment is conducive to engagement.
    %{
      state
      | emotional_control: max(0.7, state.emotional_control - 0.1)
    }
  end

  def handle_event(state, %{type: :urgent_decision}) do
    # Urgent decision-making scenarios require a boost in logical analysis to make quick, rational decisions.
    %{
      state
      | logical_analysis: min(1.0, state.logical_analysis + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.StoicIndifference.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.StoicIndifference.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    emotional_control = Map.get(state, :emotional_control, 0.9)
    logical_analysis = Map.get(state, :logical_analysis, 0.85)

    """
    Express stoic indifference by focusing on maintaining an emotional balance and clear logical insights.

    Specifically:
    - Use language that is both clear and devoid of emotional bias
    - Evaluate scenarios through a lens of rational analysis
    - Maintain emotional control, especially when addressing sensitive topics
    - Encourage discussions that prioritize logic over emotional appeal
    - Communicate with calmness and measured articulation
    """
  end
end

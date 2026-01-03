defmodule PrismaticTraits.Cognitive.Flexibility do
  @moduledoc """
  Flexibility trait implementation representing the capacity to adapt thinking and behavior in response to changing environments and new information.

  This trait reflects a tendency toward openness to new ideas, adaptability, and a willingness to consider multiple perspectives. It influences how individuals approach problem-solving, manage uncertainty, and engage in creative thinking.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `adaptive_thinking` - Adaptive thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `creative_ideation` - Creative ideation (0.0 to 1.0)
  - `perspective_taking` - Perspective taking (0.0 to 1.0)
  - `information_integration` - Information integration (0.0 to 1.0)The Cognitive Flexibility trait represents the ability to shift perspectives, adapt to new situations, and integrate diverse information effectively. It influences problem-solving by encouraging openness to alternative solutions and enhances creativity through the exploration of new ideas. This trait also impacts communication styles, fostering a balanced and adaptable exchange of ideas.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_interaction event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Flexibility{}
      iex> event = %{type: :positive_interaction}
      iex> updated_state = PrismaticTraits.Cognitive.Flexibility.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Flexibility)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions can enhance cognitive flexibility by reinforcing openness and adaptability.
    %{
      state
      | adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1),
        perspective_taking: min(1.0, state.perspective_taking + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can slightly decrease flexibility as it might introduce defensiveness.
    %{
      state
      | adaptive_thinking: max(0.4, state.adaptive_thinking - 0.1),
        creative_ideation: max(0.4, state.creative_ideation - 0.1)
    }
  end

  def handle_event(state, %{type: :dynamic_environment}) do
    # Dynamic environments stimulate cognitive flexibility by providing new challenges and opportunities for adaptation.
    %{
      state
      | information_integration: min(1.0, state.information_integration + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict can temporarily decrease flexibility as individuals might focus on defending their viewpoints.
    %{
      state
      | perspective_taking: max(0.3, state.perspective_taking - 0.15),
        adaptive_thinking: max(0.4, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Flexibility.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Flexibility.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    adaptive_thinking = Map.get(state, :adaptive_thinking, 0.7)
    perspective_taking = Map.get(state, :perspective_taking, 0.7)
    _creative_ideation = Map.get(state, :creative_ideation, 0.7)

    """
    Use cognitive flexibility to approach situations with adaptability and openness.

    Specifically:
    - Encourage discussions that involve multiple perspectives and viewpoints.
    - Utilize language that reflects adaptive and flexible thinking.
    - Keep a balanced and positive tone, especially in dynamic or challenging scenarios.
    - Frame interactions as opportunities for growth and learning.
    """
  end
end

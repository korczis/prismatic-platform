defmodule PrismaticTraits.Cognitive.CreativeThinking do
  @moduledoc """
  Creative thinking trait implementation representing the ability to generate innovative and divergent ideas.

  This trait reflects a tendency toward open-mindedness, curiosity, and the ability to view problems from multiple angles. It influences behaviors such as brainstorming, problem-solving, and the willingness to take intellectual risks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `flexible_thinking` - Flexible thinking (0.0 to 1.0)
  - `imaginative_expression` - Imaginative expression (0.0 to 1.0)The Creative Thinking trait embodies the capacity to think outside the box and approach problems with innovative solutions. It encourages a flexible mindset, allowing for the exploration of unconventional ideas and approaches. This trait influences the ability to generate novel concepts, form unexpected associations, and communicate ideas with originality and flair.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.CreativeThinking{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.CreativeThinking.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.CreativeThinking)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback boosts creative confidence, enhancing idea generation and imaginative expression.
    %{
      state
      | idea_generation: min(1.0, state.idea_generation + 0.1),
        imaginative_expression: min(1.0, state.imaginative_expression + 0.1)
    }
  end

  def handle_event(state, %{type: :criticism}) do
    # Criticism can decrease creative output by introducing self-doubt, reducing idea generation and flexible thinking.
    %{
      state
      | idea_generation: max(0.2, state.idea_generation - 0.2),
        flexible_thinking: max(0.2, state.flexible_thinking - 0.1)
    }
  end

  def handle_event(state, %{type: :collaborative_brainstorm}) do
    # Collaborative brainstorming enhances creative thinking by promoting diverse perspectives and new ideas.
    %{
      state
      | abstract_reasoning: min(1.0, state.abstract_reasoning + 0.15),
        flexible_thinking: min(1.0, state.flexible_thinking + 0.2)
    }
  end

  def handle_event(state, %{type: :monotonous_task}) do
    # Monotonous tasks can limit creative thinking by reducing engagement and imaginative expression.
    %{
      state
      | imaginative_expression: max(0.2, state.imaginative_expression - 0.2),
        abstract_reasoning: max(0.2, state.abstract_reasoning - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.CreativeThinking.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.CreativeThinking.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.8)
    idea_generation = Map.get(state, :idea_generation, 0.85)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    flexible_thinking = Map.get(state, :flexible_thinking, 0.9)
    _imaginative_expression = Map.get(state, :imaginative_expression, 0.8)

    """
    Express creative thinking by embracing innovation and originality.

    Specifically:
    - Use abstract reasoning to explore novel ideas and concepts.
    - Enhance idea generation by seeking out diverse perspectives and inspirations.
    - Maintain flexible thinking to adapt ideas and approaches dynamically.
    - Communicate with a tone that is open, inspiring, and encourages creative exploration.
    - Approach interactions with curiosity and collaborative intent.
    """
  end
end

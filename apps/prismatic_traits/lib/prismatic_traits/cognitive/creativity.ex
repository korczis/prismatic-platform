defmodule PrismaticTraits.Cognitive.Creativity do
  @moduledoc """
  Creativity trait implementation representing the ability to generate novel ideas and solutions through imaginative thinking.

  This trait reflects a tendency toward innovative, adaptive thinking and influences problem-solving, artistic expression, and the ability to think outside conventional frameworks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `divergent_thinking` - Divergent thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `artistic_expression` - Artistic expression (0.0 to 1.0)
  - `adaptive_reasoning` - Adaptive reasoning (0.0 to 1.0)
  - `innovative_communication` - Innovative communication (0.0 to 1.0)Creativity is the cognitive trait that enables individuals to generate original ideas and concepts, often by thinking divergently and making novel connections between seemingly unrelated things. It influences behaviors such as problem-solving, artistic endeavors, and the ability to adapt to new situations with fresh perspectives. Individuals high in creativity often exhibit a flexible communication style, utilizing metaphors and analogies to convey complex ideas.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Creativity{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.Creativity.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Creativity)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces creative confidence, enhancing divergent thinking and artistic expression
    %{
      state
      | divergent_thinking: min(1.0, state.divergent_thinking + 0.1),
        artistic_expression: min(1.0, state.artistic_expression + 0.1)
    }
  end

  def handle_event(state, %{type: :criticism}) do
    # Criticism might dampen creativity by reducing confidence, particularly affecting artistic expression
    %{
      state
      | artistic_expression: max(0.5, state.artistic_expression - 0.15),
        divergent_thinking: max(0.6, state.divergent_thinking - 0.1)
    }
  end

  def handle_event(state, %{type: :new_experience}) do
    # New experiences stimulate creativity by exposing individuals to different perspectives
    %{
      state
      | adaptive_reasoning: min(1.0, state.adaptive_reasoning + 0.2),
        innovative_communication: min(1.0, state.innovative_communication + 0.15)
    }
  end

  def handle_event(state, %{type: :stressful_situation}) do
    # Stress can impede creative processes, affecting problem-solving and adaptive reasoning
    %{
      state
      | problem_solving: max(0.5, state.problem_solving - 0.2),
        adaptive_reasoning: max(0.5, state.adaptive_reasoning - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Creativity.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Creativity.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    divergent_thinking = Map.get(state, :divergent_thinking, 0.8)
    artistic_expression = Map.get(state, :artistic_expression, 0.85)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    _adaptive_reasoning = Map.get(state, :adaptive_reasoning, 0.7)
    _innovative_communication = Map.get(state, :innovative_communication, 0.8)

    """
    Express creativity by embracing a broad spectrum of ideas and artistic nuances.

    Specifically:
    - Utilize metaphorical language to illustrate complex thoughts, enhancing artistic expression
    - Encourage brainstorming sessions that promote divergent thinking to generate innovative solutions
    - Avoid rigid structures, allowing thoughts to flow freely and organically
    - Maintain a tone of enthusiasm and wonder to inspire creativity in others
    """
  end
end

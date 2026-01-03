defmodule PrismaticTraits.Cognitive.AdventurousThinking do
  @moduledoc """
  Adventurous thinking trait implementation representing the inclination toward exploring new ideas, embracing uncertainty, and venturing into uncharted territories of thought.

  This trait reflects a tendency toward creativity, risk-taking, and curiosity, and influences behaviors such as seeking innovative solutions, adapting to change, and thriving in dynamic environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creativity` - Creativity (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `curiosity` - Curiosity (0.0 to 1.0)
  - `adaptive_thinking` - Adaptive thinking (0.0 to 1.0)
  - `innovative_problem_solving` - Innovative problem solving (0.0 to 1.0)Adventurous Thinking is characterized by a strong desire to explore novel ideas and take intellectual risks. Individuals with this trait often challenge conventional wisdom, seek out new experiences, and are open to change and innovation. This trait influences creative problem-solving, adaptive thinking, and a proactive approach to learning.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the inspiration event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.AdventurousThinking{}
      iex> event = %{type: :inspiration}
      iex> updated_state = PrismaticTraits.Cognitive.AdventurousThinking.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdventurousThinking)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :inspiration}) do
    # Inspiration boosts creativity and innovative problem-solving, encouraging adventurous thinking.
    %{
      state
      | creativity: min(1.0, state.creativity + 0.2),
        innovative_problem_solving: min(1.0, state.innovative_problem_solving + 0.15)
    }
  end

  def handle_event(state, %{type: :challenge}) do
    # Challenges enhance adaptive thinking and risk-taking, fostering growth in adventurous thinking.
    %{
      state
      | adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(state, %{type: :setback}) do
    # Setbacks can cause a temporary dip in creative and adaptive thinking, requiring recovery time.
    %{
      state
      | creativity: max(0.5, state.creativity - 0.15),
        adaptive_thinking: max(0.5, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(state, %{type: :routine}) do
    # Routine can dull curiosity and innovative problem-solving as novelty decreases.
    %{
      state
      | curiosity: max(0.6, state.curiosity - 0.2),
        innovative_problem_solving: max(0.7, state.innovative_problem_solving - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.AdventurousThinking.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.AdventurousThinking.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    creativity = Map.get(state, :creativity, 0.8)
    curiosity = Map.get(state, :curiosity, 0.9)

    """
    Express Adventurous Thinking by exploring abstract ideas and uncharted territories of thought.

    Specifically:
    - With creativity levels at #{creativity}, focus on generating unique ideas and novel solutions.
    - Maintain a high level of curiosity at #{curiosity}, driving exploration and discovery.
    - Embrace uncertainty and view challenges as opportunities for innovation.
    - Encourage open dialogue and collaborative brainstorming.
    - Cultivate a mindset of growth and continuous learning.
    """
  end
end

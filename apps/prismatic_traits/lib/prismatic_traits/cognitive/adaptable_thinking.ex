defmodule PrismaticTraits.Cognitive.AdaptableThinking do
  @moduledoc """
  Adaptable_thinking trait implementation representing the ability to flexibly adjust thought processes to new information and changing environments.

  This trait reflects a tendency toward cognitive flexibility and creative problem solving, influencing behaviors such as open-mindedness, innovation in approach, and resilience in dynamic situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `flexible_problem_solving` - Flexible problem solving (0.0 to 1.0)
  - `creative_idea_generation` - Creative idea generation (0.0 to 1.0)
  - `resilience_to_change` - Resilience to change (0.0 to 1.0)
  - `open_minded_communication` - Open minded communication (0.0 to 1.0)
  - `dynamic_adaptability` - Dynamic adaptability (0.0 to 1.0)Adaptable thinking represents a cognitive style characterized by flexibility, open-mindedness, and creative problem solving. It influences an individual's ability to adjust to new information, handle change, and approach problems with innovative solutions. This trait often manifests in dynamic communication styles that reflect a willingness to explore and integrate diverse perspectives.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.AdaptableThinking{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.AdaptableThinking.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptableThinking)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances adaptable thinking by boosting confidence in flexible problem solving
    %{
      state
      | flexible_problem_solving: min(1.0, state.flexible_problem_solving + 0.1),
        creative_idea_generation: min(1.0, state.creative_idea_generation + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can momentarily decrease adaptability, making one cautious in creative endeavors
    %{
      state
      | flexible_problem_solving: max(0.5, state.flexible_problem_solving - 0.1),
        creative_idea_generation: max(0.5, state.creative_idea_generation - 0.1)
    }
  end

  def handle_event(state, %{type: :exposure_to_new_ideas}) do
    # Exposure to new ideas significantly boosts creative idea generation and open minded communication
    %{
      state
      | creative_idea_generation: min(1.0, state.creative_idea_generation + 0.15),
        open_minded_communication: min(1.0, state.open_minded_communication + 0.1)
    }
  end

  def handle_event(state, %{type: :stressful_situation}) do
    # Stressful situations may temporarily hinder adaptability, reducing dynamic adaptability
    %{
      state
      | dynamic_adaptability: max(0.6, state.dynamic_adaptability - 0.1),
        resilience_to_change: max(0.6, state.resilience_to_change - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.AdaptableThinking.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.AdaptableThinking.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    flexible_problem_solving = Map.get(state, :flexible_problem_solving, 0.7)
    creative_idea_generation = Map.get(state, :creative_idea_generation, 0.7)
    open_minded_communication = Map.get(state, :open_minded_communication, 0.7)

    """
    Express adaptable thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, leveraging flexible problem solving
    - Identify underlying patterns and connections, utilizing creative idea generation
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance, emphasizing open minded communication
    """
  end
end

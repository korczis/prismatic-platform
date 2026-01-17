defmodule PrismaticTraits.Cognitive.AdaptiveResilience do
  @moduledoc """
  Adaptive_resilience trait implementation representing a dynamic ability to recover quickly from challenges and adapt to new circumstances.

  This trait reflects a tendency toward flexibility, resourcefulness, and influences how individuals navigate stress, overcome setbacks, and embrace change.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.AdaptiveResilience{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.AdaptiveResilience.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptiveResilience)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback enhances adaptive resilience by boosting confidence and motivation.
    %{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_change}) do
    # Unexpected changes can initially disrupt resilience but may lead to growth with proper adaptation.
    %{
      state
      | adaptability: max(0.5, state.adaptability - 0.1),
        problem_solving: max(0.6, state.problem_solving - 0.05)
    }
  end

  def handle_event(state, %{type: :resource_scarcity}) do
    # Scarcity of resources challenges resilience, requiring individuals to adjust and find new solutions.
    %{
      state
      | innovation_initiatives: max(0.5, state.innovation_initiatives - 0.1),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_resolution}) do
    # Successfully resolving conflicts can enhance resilience by reinforcing problem-solving and emotional regulation skills.
    %{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.AdaptiveResilience.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.AdaptiveResilience.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _stress_management = Map.get(state, :stress_management, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.8)
    # Not directly used in the prompt
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express adaptive resilience by focusing on maintaining composure and promoting growth through change.

    Specifically:
    - Encourage a calm and composed demeanor in stressful situations, utilizing stress management techniques
    - Highlight the importance of adapting to new circumstances with a flexible mindset
    - Foster a growth-oriented perspective, viewing challenges as opportunities for development
    - Communicate with optimism and a forward-looking approach, inspiring confidence in others
    """
  end
end

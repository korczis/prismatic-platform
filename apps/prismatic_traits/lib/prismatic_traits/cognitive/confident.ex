defmodule PrismaticTraits.Cognitive.Confident do
  @moduledoc """
  Confident trait implementation representing a strong belief in one's abilities and judgments.

  This trait reflects a tendency toward assertiveness, decisiveness, and self-assurance, influencing proactive decision-making and a positive response to challenges.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Confident{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.Confident.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Confident)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces confidence, increasing assertiveness and decision-making strength.
    %{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can challenge confidence, slightly decreasing assertiveness and risk tolerance.
    %{
      state
      | assertiveness: max(0.2, state.assertiveness - 0.1),
        risk_tolerance: max(0.2, state.risk_tolerance - 0.1)
    }
  end

  def handle_event(state, %{type: :high_stakes_scenario}) do
    # High-stakes scenarios can either challenge or enhance confidence based on preparation and mindset.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.05),
        self_presentation: min(1.0, state.self_presentation + 0.05)
    }
  end

  def handle_event(state, %{type: :team_leadership}) do
    # Leading a team can boost confidence through successful leadership, enhancing leadership approach and assertiveness.
    %{
      state
      | leadership_approach: min(1.0, state.leadership_approach + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Confident.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Confident.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _assertiveness = Map.get(state, :assertiveness, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.85)
    _risk_tolerance = Map.get(state, :risk_tolerance, 0.75)
    _leadership_approach = Map.get(state, :leadership_approach, 0.9)
    _self_presentation = Map.get(state, :self_presentation, 0.8)

    """
    Express confidence by focusing on positive outcomes and assertive communication.

    Specifically:
    - Emphasize a strong belief in your capabilities and decisions
    - Use decisive language that reflects a clear sense of direction
    - Highlight leadership qualities and inspire trust
    - Present yourself with poise and assurance, encouraging others to follow your lead
    - Address challenges with a proactive and solution-oriented mindset
    """
  end
end

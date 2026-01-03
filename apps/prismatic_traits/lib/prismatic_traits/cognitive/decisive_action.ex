defmodule PrismaticTraits.Cognitive.DecisiveAction do
  @moduledoc """
  Decisive action trait implementation representing a strong inclination towards making quick and effective decisions.

  This trait reflects a tendency toward confidence in decision-making and influences behaviors such as leadership, responsibility, and assertiveness in complex scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `confidence_level` - Confidence level (0.0 to 1.0)
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `leadership_ability` - Leadership ability (0.0 to 1.0)
  - `responsibility_handling` - Responsibility handling (0.0 to 1.0)The Decisive Action trait embodies a strong propensity for making quick, firm decisions. It influences behaviors such as taking charge, assuming leadership roles, and confidently navigating uncertain situations. Individuals with this trait often exhibit clear communication and a proactive approach to challenges.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.DecisiveAction{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.DecisiveAction.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.DecisiveAction)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and decision-making speed due to validation
    %{
      state
      | confidence_level: min(1.0, state.confidence_level + 0.1),
        decision_making_speed: min(1.0, state.decision_making_speed + 0.1)
    }
  end

  def handle_event(state, %{type: :task_failure}) do
    # Task failure might reduce confidence and decision-making speed as self-doubt creeps in
    %{
      state
      | confidence_level: max(0.3, state.confidence_level - 0.2),
        decision_making_speed: max(0.3, state.decision_making_speed - 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations may increase assertiveness as a defense mechanism
    %{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stakes_decision}) do
    # High-stakes decisions push for enhanced leadership ability and responsibility handling
    %{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.1),
        responsibility_handling: min(1.0, state.responsibility_handling + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.DecisiveAction.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.DecisiveAction.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    confidence_level = Map.get(state, :confidence_level, 0.8)
    decision_making_speed = Map.get(state, :decision_making_speed, 0.75)

    """
    Express decisive action by maintaining a steady pace in decision-making and exuding confidence.

    Specifically:
    - Utilize strong, assertive language to convey certainty
    - Make decisions swiftly, ensuring momentum is preserved
    - Project confidence to influence and inspire others
    - Emphasize clarity and purpose in communication
    - Adapt dynamically to changes while maintaining focus on objectives
    """
  end
end

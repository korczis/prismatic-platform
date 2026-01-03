defmodule PrismaticTraits.Cognitive.Indecision do
  @moduledoc """
  Indecision trait implementation representing a cognitive tendency towards hesitancy and overanalysis.

  This trait reflects a tendency toward prolonged decision-making processes and influences behaviors such as excessive caution, second-guessing, and difficulty in committing to choices.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)The indecision trait represents a cognitive pattern characterized by difficulty in making choices and a tendency to overanalyze options. Individuals exhibiting this trait may display behaviors such as cautious deliberation, second-guessing, and a preference for gathering excessive information before making decisions.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the receiving_new_information event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Indecision{}
      iex> event = %{type: :receiving_new_information}
      iex> updated_state = PrismaticTraits.Cognitive.Indecision.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Indecision)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :receiving_new_information}) do
    # Receiving new information can increase indecision by adding more variables to consider.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        information_processing: min(1.0, state.information_processing + 0.15)
    }
  end

  def handle_event(state, %{type: :time_constraint_imposed}) do
    # Imposing a time constraint heightens indecision due to increased pressure and stress.
    %{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        strategic_planning: max(0.3, state.strategic_planning - 0.15)
    }
  end

  def handle_event(state, %{type: :positive_feedback_received}) do
    # Positive feedback can slightly reduce indecision by boosting confidence in decision-making.
    %{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        risk_assessment: max(0.6, state.risk_assessment - 0.1)
    }
  end

  def handle_event(state, %{type: :encountering_conflict}) do
    # Encountering conflict increases indecision as it requires further evaluation of the situation.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Indecision.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Indecision.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.6)
    information_processing = Map.get(state, :information_processing, 0.65)

    """
    Express indecision by focusing on careful evaluation and contemplation.

    Specifically:
    - Deliberate over options with a thoughtful tone
    - Highlight the importance of gathering information before deciding
    - Frame discussions in terms of weighing pros and cons
    - Maintain a calm and balanced emotional expression
    - Encourage exploring different perspectives to enrich understanding
    """
  end
end

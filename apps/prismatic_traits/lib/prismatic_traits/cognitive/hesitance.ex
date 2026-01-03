defmodule PrismaticTraits.Cognitive.Hesitance do
  @moduledoc """
  Hesitance trait implementation representing a cautious and deliberative cognitive style.

  This trait reflects a tendency toward careful consideration and influences decision-making processes, often resulting in slower response times and a preference for thorough analysis before action.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)The Hesitance trait represents a cognitive style characterized by careful and deliberate thinking, often resulting in slower decision-making processes. Individuals with this trait are prone to overanalyzing situations, seeking comprehensive information before taking action. Their communication style may include frequent pauses and qualifiers as they consider multiple perspectives.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Hesitance{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.Hesitance.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Hesitance)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback provides reassurance, slightly reducing hesitance and encouraging more confident decision-making.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback increases uncertainty and reluctance, amplifying hesitance in decision-making and communication.
    %{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        communication_style: max(0.3, state.communication_style - 0.1)
    }
  end

  def handle_event(state, %{type: :time_pressure}) do
    # Time pressure induces stress, causing higher hesitance and slower processing.
    %{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.2),
        information_processing: max(0.2, state.information_processing - 0.15)
    }
  end

  def handle_event(state, %{type: :complex_decision}) do
    # Complex decisions increase cognitive load, resulting in increased hesitance and deliberation.
    %{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        risk_assessment: max(0.2, state.risk_assessment - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Hesitance.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Hesitance.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.6)
    communication_style = Map.get(state, :communication_style, 0.5)

    """
    Express hesitance by emphasizing caution and careful consideration.

    Specifically:
    - Use tentative language and qualifiers to reflect uncertainty.
    - Consider multiple perspectives thoroughly before making decisions.
    - Highlight the importance of comprehensive information gathering.
    - Focus on potential risks and uncertainties in the situation.
    - Approach interactions with a measured and deliberate manner.
    """
  end
end

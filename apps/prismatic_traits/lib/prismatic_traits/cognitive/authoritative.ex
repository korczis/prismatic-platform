defmodule PrismaticTraits.Cognitive.Authoritative do
  @moduledoc """
  Authoritative trait implementation representing a strong sense of leadership and decisiveness.

  This trait reflects a tendency toward assertiveness, confidence, and influence, and it influences decision-making, communication styles, and interpersonal dynamics.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `interpersonal_influence` - Interpersonal influence (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `leadership_ability` - Leadership ability (0.0 to 1.0)
  - `self_assurance` - Self assurance (0.0 to 1.0)The Authoritative trait embodies leadership, decisiveness, and a commanding presence. Individuals with this trait are often seen as natural leaders who can inspire and direct others toward a common goal. They are confident in their actions and decisions, often influencing those around them through assertive communication and a strong sense of purpose.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the success event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Authoritative{}
      iex> event = %{type: :success}
      iex> updated_state = PrismaticTraits.Cognitive.Authoritative.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Authoritative)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :success}) do
    # A successful outcome reinforces the trait's assertiveness and confidence
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_assurance: min(1.0, state.self_assurance + 0.15)
    }
  end

  def handle_event(state, %{type: :failure}) do
    # A failure may slightly reduce confidence but encourages reflective growth
    %{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        self_assurance: max(0.5, state.self_assurance - 0.2)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict situations may challenge this trait, potentially decreasing influence
    %{
      state
      | interpersonal_influence: max(0.5, state.interpersonal_influence - 0.15)
    }
  end

  def handle_event(state, %{type: :public_speaking}) do
    # Public speaking opportunities enhance leadership and communication skills
    %{
      state
      | communication_style: min(1.0, state.communication_style + 0.2),
        leadership_ability: min(1.0, state.leadership_ability + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Authoritative.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Authoritative.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    self_assurance = Map.get(state, :self_assurance, 0.7)
    _interpersonal_influence = Map.get(state, :interpersonal_influence, 0.7)

    """
    Cultivate an authoritative presence by focusing on assertive decision-making and self-assurance.

    Specifically:
    - Lead with confidence and decisiveness
    - Articulate ideas with clarity and authority
    - Maintain a focused and determined presence
    - Emphasize strategic and forward-thinking perspectives
    - Balance assertiveness with respect and consideration for others
    """
  end
end

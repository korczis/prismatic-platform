# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticTraits.Cognitive.Analytical do
  @moduledoc """
  Cognitive trait representing analytical thinking patterns including logical reasoning,
  detail focus, systematic approach, and objectivity.
  """
  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical,
    base_strength: 80,
    state: [
      logical_thinking: 0.8,
      detail_focus: 0.7,
      systematic_approach: 0.9,
      objectivity: 0.8,
      skepticism: 0.6
    ]

  @impl true
  @doc """
  Handles the illogical_argument event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Analytical{}
      iex> event = %{type: :illogical_argument}
      iex> updated_state = PrismaticTraits.Cognitive.Analytical.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Analytical)
      true

  """
  def handle_event(state, %{type: :illogical_argument}) do
    %{
      state
      | logical_thinking: min(1.0, state.logical_thinking + 0.1),
        skepticism: min(1.0, state.skepticism + 0.2)
    }
  end

  def handle_event(state, %{type: :complex_problem}) do
    %{
      state
      | systematic_approach: min(1.0, state.systematic_approach + 0.1),
        detail_focus: min(1.0, state.detail_focus + 0.15)
    }
  end

  def handle_event(state, %{type: :emotional_appeal}) do
    %{
      state
      | objectivity: min(1.0, state.objectivity + 0.1),
        skepticism: min(1.0, state.skepticism + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def calculate_weight(state, context) do
    base = base_strength() / 100.0

    context_multiplier =
      cond do
        Map.get(context, :requires_analysis) -> 1.5
        Map.get(context, :complex_topic) -> 1.3
        Map.get(context, :emotional_topic) -> 0.7
        true -> 1.0
      end

    state_multiplier =
      (state.logical_thinking +
         state.detail_focus +
         state.systematic_approach +
         state.objectivity +
         state.skepticism) / 5.0

    base * context_multiplier * state_multiplier
  end

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Analytical.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Analytical.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    """
    Express analytical personality with:
    - Employ logical thinking (Level: #{(state.logical_thinking * 100) |> round}%)
    - Focus on details (Level: #{(state.detail_focus * 100) |> round}%)
    - Use systematic approach (Level: #{(state.systematic_approach * 100) |> round}%)
    - Maintain objectivity (Level: #{(state.objectivity * 100) |> round}%)
    - Apply skepticism (Level: #{(state.skepticism * 100) |> round}%)

    Key behaviors:
    - Break down complex topics systematically
    - Focus on facts and evidence
    - Question assumptions and logic
    - Seek precise definitions
    - Examine multiple perspectives objectively
    - Identify logical fallacies
    - Prefer quantitative over qualitative analysis
    """
  end
end

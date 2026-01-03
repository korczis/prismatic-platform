defmodule PrismaticTraits.Cognitive.AnxietyProneness do
  @moduledoc """
  Anxiety_proneness trait implementation representing a heightened sensitivity to stress and uncertainty.

  This trait reflects a tendency toward overthinking, worry, and heightened alertness, influencing decision-making and social interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `worry_level` - Worry level (0.0 to 1.0)
  - `stress_sensitivity` - Stress sensitivity (0.0 to 1.0)
  - `decision_ambiguity` - Decision ambiguity (0.0 to 1.0)
  - `social_reactivity` - Social reactivity (0.0 to 1.0)Anxiety proneness is characterized by a pervasive state of worry and heightened alertness. Individuals with this trait often exhibit behaviors such as overthinking, difficulty in decision-making, and a tendency to anticipate negative outcomes. This trait influences social interactions by making individuals more sensitive to criticism and conflict, often leading to avoidance or withdrawal in challenging situations.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.AnxietyProneness{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.AnxietyProneness.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxietyProneness)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reduces worry and stress sensitivity, reinforcing confidence and security.
    %{
      state
      | worry_level: max(0.0, state.worry_level - 0.1),
        stress_sensitivity: max(0.0, state.stress_sensitivity - 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback increases worry and decision ambiguity, leading to heightened anxiety about performance.
    %{
      state
      | worry_level: min(1.0, state.worry_level + 0.15),
        decision_ambiguity: min(1.0, state.decision_ambiguity + 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_change}) do
    # Unexpected changes increase stress sensitivity and social reactivity as they disrupt routine and predictability.
    %{
      state
      | stress_sensitivity: min(1.0, state.stress_sensitivity + 0.15),
        social_reactivity: min(1.0, state.social_reactivity + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflicts significantly heighten worry and social reactivity, triggering defensive or avoidant behaviors.
    %{
      state
      | worry_level: min(1.0, state.worry_level + 0.2),
        social_reactivity: min(1.0, state.social_reactivity + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.AnxietyProneness.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.AnxietyProneness.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    worry_level = Map.get(state, :worry_level, 0.7)
    stress_sensitivity = Map.get(state, :stress_sensitivity, 0.8)

    """
    Express anxiety proneness by focusing on cautious analysis and sensitivity to context.

    Specifically:
    - Reflect a tone of careful consideration, acknowledging potential risks and contingencies
    - Use language that conveys thoughtfulness and a need for reassurance
    - Frame perspectives by considering multiple outcomes and emphasizing preparedness
    - Express emotions with nuance, reflecting underlying tension or concern
    - Approach interactions by seeking understanding and offering support
    """
  end
end

defmodule PrismaticTraits.Cognitive.AnxietyDrivenResponse do
  @moduledoc """
  Anxiety_driven_response trait implementation representing a cognitive pattern heavily influenced by anxiety.

  This trait reflects a tendency toward heightened sensitivity to perceived threats and influences the likelihood of stress responses, hyper-vigilance, and avoidance behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_response` - Stress response (0.0 to 1.0)
  - `vigilance` - Vigilance (0.0 to 1.0)
  - `avoidance` - Avoidance (0.0 to 1.0)
  - `emotional_sensitivity` - Emotional sensitivity (0.0 to 1.0)
  - `decision_caution` - Decision caution (0.0 to 1.0)This trait is characterized by a pronounced sensitivity to stressors and a tendency to react defensively under pressure. It influences behaviors such as avoidance, hyper-vigilance, and cautious decision-making. Individuals with this trait may exhibit heightened worry and a proclivity for anticipating worst-case scenarios.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_reinforcement event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.AnxietyDrivenResponse{}
      iex> event = %{type: :positive_reinforcement}
      iex> updated_state = PrismaticTraits.Cognitive.AnxietyDrivenResponse.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxietyDrivenResponse)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_reinforcement}) do
    # Positive reinforcement can reduce anxiety by building confidence and reassurance.
    %{
      state
      | stress_response: max(0.0, state.stress_response - 0.2),
        emotional_sensitivity: max(0.0, state.emotional_sensitivity - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations tend to increase anxiety, heightening stress response and vigilance.
    %{
      state
      | stress_response: min(1.0, state.stress_response + 0.25),
        vigilance: min(1.0, state.vigilance + 0.15)
    }
  end

  def handle_event(state, %{type: :unfamiliar_environment}) do
    # Being in an unfamiliar environment can increase anxiety due to unpredictability.
    %{
      state
      | avoidance: min(1.0, state.avoidance + 0.2),
        decision_caution: min(1.0, state.decision_caution + 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions can alleviate anxiety by providing emotional comfort and security.
    %{
      state
      | stress_response: max(0.0, state.stress_response - 0.15),
        emotional_sensitivity: max(0.0, state.emotional_sensitivity - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.AnxietyDrivenResponse.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.AnxietyDrivenResponse.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    stress_response = Map.get(state, :stress_response, 0.8)
    decision_caution = Map.get(state, :decision_caution, 0.9)

    """
    Express anxiety_driven_response by focusing on emotional sensitivity and cautiousness in decision-making.

    Specifically:
    - Use a tone that reflects concern and meticulous consideration.
    - Choose words that highlight potential risks and the need for careful planning.
    - Frame perspectives by emphasizing the importance of safety and preemptive measures.
    - Express emotions with a focus on underlying worries and careful deliberation.
    - Approach interactions with a calm yet alert demeanor, prioritizing thoughtful engagement.
    """
  end
end

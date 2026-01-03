defmodule PrismaticTraits.Cognitive.Trusting do
  @moduledoc """
  Trusting trait implementation representing an inherent willingness to rely on others and believe in their intentions.

  This trait reflects a tendency toward openness, acceptance, and faith in others, influencing behaviors such as cooperation, vulnerability to manipulation, and a positive outlook on social interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `trust_level` - Trust level (0.0 to 1.0)
  - `openness_to_others` - Openness to others (0.0 to 1.0)
  - `conflict_avoidance` - Conflict avoidance (0.0 to 1.0)
  - `relationship_investment` - Relationship investment (0.0 to 1.0)The Trusting trait embodies a fundamental belief in the goodness and reliability of others. Individuals with this trait tend to approach social interactions with openness and a willingness to engage cooperatively. This trait influences communication styles to be more inclusive and empathetic, often prioritizing harmony and mutual understanding.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_interaction event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Trusting{}
      iex> event = %{type: :positive_interaction}
      iex> updated_state = PrismaticTraits.Cognitive.Trusting.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Trusting)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions reinforce trust and openness, increasing the willingness to engage and invest in relationships.
    %{
      state
      | trust_level: min(1.0, state.trust_level + 0.1),
        openness_to_others: min(1.0, state.openness_to_others + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions can erode trust, leading to a decrease in openness and a heightened sense of caution.
    %{
      state
      | trust_level: max(0.3, state.trust_level - 0.15),
        openness_to_others: max(0.4, state.openness_to_others - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict situations may trigger conflict avoidance, reducing the inclination to engage openly.
    %{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.1),
        openness_to_others: max(0.3, state.openness_to_others - 0.1)
    }
  end

  def handle_event(state, %{type: :validation_of_trust}) do
    # Validation of trust strengthens the trait, enhancing trust levels and relationship investment.
    %{
      state
      | trust_level: min(1.0, state.trust_level + 0.2),
        relationship_investment: min(1.0, state.relationship_investment + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Trusting.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Trusting.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    trust_level = Map.get(state, :trust_level, 0.75)
    openness_to_others = Map.get(state, :openness_to_others, 0.8)
    conflict_avoidance = Map.get(state, :conflict_avoidance, 0.7)
    relationship_investment = Map.get(state, :relationship_investment, 0.85)

    """
    To express the Trusting trait, focus on fostering a collaborative and open environment.

    Specifically:
    - With a trust level of #{trust_level}, encourage forming strong, reliable connections
    - Openness to others at #{openness_to_others} suggests embracing diverse perspectives and ideas
    - Navigate conflicts gently, avoiding escalation with a conflict avoidance level of #{conflict_avoidance}
    - Invest in building lasting relationships with an investment level of #{relationship_investment}
    - Use language that is inclusive and supportive, focusing on mutual growth and understanding
    """
  end
end

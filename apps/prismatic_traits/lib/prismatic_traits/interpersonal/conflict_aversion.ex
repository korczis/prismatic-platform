defmodule PrismaticTraits.Interpersonal.ConflictAversion do
  @moduledoc """
  Conflict_aversion trait implementation representing a natural inclination to avoid disputes and seek harmonious interactions.

  This trait reflects a tendency toward maintaining peace and influences behaviors that prioritize consensus and understanding over confrontation.Conflict aversion embodies a preference for harmonious interactions and a tendency to avoid disputes. Individuals with this trait often prioritize consensus and seek peaceful resolutions to disagreements. This trait influences communication styles by encouraging diplomatic language and an emphasis on mutual understanding.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces conflict aversion traits, enhancing communication and relationship management
    %{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        relationship_management: min(1.0, state.relationship_management + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback might challenge conflict aversion, decreasing emotional resilience
    %{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Direct conflict situations can strain conflict aversion, affecting decision making and stress management
    %{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        stress_management: max(0.2, state.stress_management - 0.15)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # A supportive environment boosts all conflict aversion aspects, especially relationship management
    %{
      state
      | relationship_management: min(1.0, state.relationship_management + 0.2),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.ConflictAversion.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.ConflictAversion.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _communication_style = Map.get(state, :communication_style, 0.75)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.65)

    """
    Express conflict_aversion by maintaining a focus on harmony and mutual understanding.

    Specifically:
    - Use a soft, persuasive tone that encourages agreement
    - Select words that convey peace and unity
    - Approach discussions with a mindset of shared goals
    - Keep emotional expression calm and steady, emphasizing understanding
    - Navigate interactions with an emphasis on resolving differences amicably
    """
  end
end

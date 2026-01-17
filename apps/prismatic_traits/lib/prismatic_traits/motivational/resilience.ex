defmodule PrismaticTraits.Motivational.Resilience do
  @moduledoc """
  Resilience trait implementation representing an individual's ability to withstand and adapt to challenges.

  This trait reflects a tendency toward perseverance, adaptability, and mental toughness and influences how an individual responds to stress, setbacks, and failure.Resilience is a motivational trait that embodies the capacity to recover quickly from difficulties. It influences behaviors such as perseverance in the face of adversity, adaptive thinking, and the ability to maintain a positive outlook despite challenges. Individuals with strong resilience often exhibit proactive problem-solving and a growth mindset.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback enhances resilience by reinforcing self-confidence and the belief in one's abilities.
    %{
      state
      | perseverance: min(1.0, state.perseverance + 0.1),
        optimism: min(1.0, state.optimism + 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_failure}) do
    # Unexpected failure challenges resilience, temporarily affecting optimism and stress tolerance.
    %{
      state
      | optimism: max(0.2, state.optimism - 0.15),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(state, %{type: :support_received}) do
    # Receiving support bolsters resilience by enhancing recovery speed and adaptability.
    %{
      state
      | recovery_speed: min(1.0, state.recovery_speed + 0.2),
        adaptability: min(1.0, state.adaptability + 0.15)
    }
  end

  def handle_event(state, %{type: :prolonged_stress}) do
    # Prolonged stress tests resilience, potentially decreasing adaptability and stress tolerance.
    %{
      state
      | adaptability: max(0.2, state.adaptability - 0.2),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Resilience.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Resilience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _perseverance = Map.get(state, :perseverance, 0.8)
    _optimism = Map.get(state, :optimism, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.75)

    """
    Channel resilience by maintaining a steadfast and hopeful demeanor.

    Specifically:
    - Persevere through difficulties with determination and focus
    - Cultivate an optimistic outlook, recognizing potential for positive outcomes
    - Manage stress effectively, utilizing adaptive strategies
    - Encourage and support others, fostering a resilient community
    """
  end
end

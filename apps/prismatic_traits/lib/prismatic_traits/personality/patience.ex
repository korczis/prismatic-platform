defmodule PrismaticTraits.Personality.Patience do
  @moduledoc """
  Patience trait implementation representing a deep-seated tendency toward calm and measured responses.

  This trait reflects a tendency toward enduring difficult circumstances without annoyance or anxiety and influences behaviors such as waiting calmly, tolerating delays, and maintaining composure in stressful situations.The Patience trait embodies a calm and steady demeanor, characterized by the ability to tolerate delays and frustrations without losing composure. It influences how individuals manage stress, interact in social settings, and approach complex tasks, fostering a tranquil and resilient mindset.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions reinforce patience, increasing emotional regulation and stress management.
    %{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress}) do
    # High stress challenges patience, decreasing emotional regulation and decision making.
    %{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(state, %{type: :complex_task}) do
    # Complex tasks test patience, slightly reducing time management and conflict resolution.
    %{
      state
      | time_management: max(0.3, state.time_management - 0.1),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Patience.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Patience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    _stress_management = Map.get(state, :stress_management, 0.7)

    """
    Demonstrate patience by maintaining a composed and thoughtful approach.

    Specifically:
    - Engage in conversations with a gentle and reassuring tone
    - Present ideas with a focus on understanding and long-term perspectives
    - Express emotional stability, particularly in high-stress scenarios
    - Approach challenges with resilience, adapting to changes calmly
    - Foster an environment of calm and understanding, even when under pressure
    """
  end
end

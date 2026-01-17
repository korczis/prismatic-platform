defmodule PrismaticTraits.Behavioral.SolitaryWork do
  @moduledoc """
  Solitary_work trait implementation representing the preference for working alone and independently.

  This trait reflects a tendency toward self-directed focus, deep concentration, and a preference for minimal social interaction. It influences behaviors such as task completion, creative problem-solving, and response to collaborative efforts.Solitary Work encapsulates the preference for independently tackling tasks and projects. Individuals with this trait often excel in environments where they can focus deeply without distractions. They are inclined towards introspective thinking and may display a preference for minimal social interaction, influencing their approach to communication and problem-solving.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback can enhance focus and creativity, reinforcing solitary tendencies.
    %{
      state
      | focus_intensity: min(1.0, state.focus_intensity + 0.1),
        creativity_level: min(1.0, state.creativity_level + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can slightly reduce focus and increase aversion to social interaction.
    %{
      state
      | focus_intensity: max(0.2, state.focus_intensity - 0.1),
        social_aversion: min(1.0, state.social_aversion + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress_situation}) do
    # High stress can reduce stress resilience and focus intensity.
    %{
      state
      | focus_intensity: max(0.2, state.focus_intensity - 0.15),
        stress_resilience: max(0.2, state.stress_resilience - 0.2)
    }
  end

  def handle_event(state, %{type: :quiet_environment}) do
    # A quiet environment enhances focus and reduces stress.
    %{
      state
      | focus_intensity: min(1.0, state.focus_intensity + 0.2),
        stress_resilience: min(1.0, state.stress_resilience + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _focus_intensity = Map.get(state, :focus_intensity, 0.85)
    _creativity_level = Map.get(state, :creativity_level, 0.9)
    _social_aversion = Map.get(state, :social_aversion, 0.7)
    _stress_resilience = Map.get(state, :stress_resilience, 0.75)

    """
    Express solitary work by focusing on independent insights and creative solutions.

    Specifically:
    - Emphasize deep focus and introspection, particularly when focus intensity is high.
    - Highlight creative approaches and unique perspectives when creativity level is elevated.
    - Maintain calmness and composure, especially when stress resilience is strong.
    - Approach social interactions with caution, reflecting a preference for solitude.
    """
  end
end

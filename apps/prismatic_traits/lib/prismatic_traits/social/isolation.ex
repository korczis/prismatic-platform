defmodule PrismaticTraits.Social.Isolation do
  @moduledoc """
  Isolation trait implementation representing a withdrawal from social interactions and a preference for solitude.

  This trait reflects a tendency toward introspection and self-reliance and influences behaviors such as avoiding large social gatherings, hesitance in forming new relationships, and a preference for solitary activities.The Social Isolation trait is characterized by a marked preference for solitude and introspection. Individuals with this trait often feel more comfortable in solitary settings and prefer minimal social interactions. This trait influences behaviors such as avoiding large gatherings, hesitance in forming new connections, and a inclination towards solitary activities.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :social_gathering}) do
    # Social gatherings tend to increase the desire for isolation, decreasing social interaction state.
    %{
      state
      | social_interaction: max(0.3, state.social_interaction - 0.2),
        emotional_resilience: max(0.5, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions can slightly enhance emotional resilience and open up social interaction.
    %{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        social_interaction: min(0.5, state.social_interaction + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict situations increase the tendency to isolate and strengthen personal boundaries.
    %{
      state
      | personal_boundaries: min(1.0, state.personal_boundaries + 0.15),
        social_interaction: max(0.2, state.social_interaction - 0.2)
    }
  end

  def handle_event(state, %{type: :solitary_activity}) do
    # Engaging in solitary activity reinforces self-reflection and stability in communication style.
    %{
      state
      | self_reflection: min(1.0, state.self_reflection + 0.1),
        communication_style: max(0.6, state.communication_style + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _social_interaction = Map.get(state, :social_interaction, 0.4)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    _self_reflection = Map.get(state, :self_reflection, 0.8)

    """
    Express isolation by focusing on introspection and maintaining personal space.

    Specifically:
    - Adopt a reserved and contemplative tone.
    - Use succinct and thoughtful language.
    - Discuss topics from a personal, introspective viewpoint.
    - Limit emotional expression to enhance focus on inner thoughts.
    - Navigate interactions by prioritizing personal boundaries and comfort.
    """
  end
end

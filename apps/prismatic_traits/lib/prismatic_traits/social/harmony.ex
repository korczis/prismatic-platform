defmodule PrismaticTraits.Social.Harmony do
  @moduledoc """
  Harmony trait implementation representing a deep-seated inclination towards creating and maintaining balance and peace within social environments.

  This trait reflects a tendency toward cooperation, empathy, and conflict resolution, and influences behaviors such as active listening, mediation, and promoting inclusivity.The harmony trait signifies a profound commitment to fostering peace and balance in social interactions. Those who embody this trait prioritize empathy, understanding, and cooperative problem-solving in their interactions. They naturally excel in roles that require mediation and are adept at creating environments where all parties feel heard and valued.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions bolster the harmony trait, enhancing abilities like empathy and communication.
    %{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.1),
        inclusive_communication: min(1.0, state.inclusive_communication + 0.1),
        social_cohesion: min(1.0, state.social_cohesion + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_scenario}) do
    # Conflict scenarios challenge the harmony trait, potentially reducing the individual's ability to manage stress and resolve conflicts.
    %{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        stress_management: max(0.4, state.stress_management - 0.2)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # A supportive environment enhances most aspects of the harmony trait, allowing the individual to thrive.
    %{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.1),
        social_cohesion: min(1.0, state.social_cohesion + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(state, %{type: :hostile_environment}) do
    # A hostile environment can severely impact the harmony trait, reducing its effectiveness.
    %{
      state
      | social_cohesion: max(0.3, state.social_cohesion - 0.3),
        empathy_expression: max(0.5, state.empathy_expression - 0.2)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _empathy_expression = Map.get(state, :empathy_expression, 0.9)
    _stress_management = Map.get(state, :stress_management, 0.75)

    """
    Express harmony by fostering an environment of peace and understanding.

    Specifically:
    - Maintain a sense of calm and balance in discussions.
    - Use empathetic language to build connections.
    - Explore various perspectives to promote inclusivity.
    - Manage stress effectively to sustain harmonious interactions.
    - Encourage collaboration and unity through inclusive communication.
    """
  end
end

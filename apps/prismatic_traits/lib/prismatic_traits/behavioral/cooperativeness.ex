defmodule PrismaticTraits.Behavioral.Cooperativeness do
  @moduledoc """
  Cooperativeness trait implementation representing a tendency to work harmoniously with others towards common goals.

  This trait reflects a tendency toward collaboration, empathy, and openness to others' ideas and influences how individuals engage in teamwork, handle conflict, and offer support to peers.Cooperativeness is the propensity to work effectively with others, characterized by a willingness to listen, adapt, and integrate diverse perspectives. It influences behaviors such as conflict resolution, team collaboration, and mutual support, promoting a cohesive and productive environment.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :team_success}) do
    # A successful team outcome reinforces cooperative behavior, enhancing collaboration and adaptability
    %{
      state
      | team_collaboration: min(1.0, state.team_collaboration + 0.1),
        adaptability: min(1.0, state.adaptability + 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_arose}) do
    # Conflict can challenge cooperativeness, potentially reducing conflict resolution and communication style
    %{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        communication_style: max(0.4, state.communication_style - 0.1)
    }
  end

  def handle_event(state, %{type: :new_team_formation}) do
    # Forming a new team may initially challenge cooperativeness, affecting empathy expression
    %{
      state
      | empathy_expression: max(0.6, state.empathy_expression - 0.1),
        team_collaboration: max(0.6, state.team_collaboration - 0.1)
    }
  end

  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback boosts morale, enhancing communication style and empathy
    %{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_collaboration = Map.get(state, :team_collaboration, 0.75)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    adaptability = Map.get(state, :adaptability, 0.8)
    communication_style = Map.get(state, :communication_style, 0.85)
    empathy_expression = Map.get(state, :empathy_expression, 0.9)

    """
    Express cooperativeness by emphasizing understanding and collaboration.

    With team collaboration at #{team_collaboration}, focus on building strong, cooperative relationships.
    Conflict resolution at #{conflict_resolution} suggests a need to address disagreements constructively.
    Maintain adaptability at #{adaptability} by being open to changes and new ideas.
    Communication style at #{communication_style} should be clear and inclusive, fostering mutual respect.
    Empathy expression at #{empathy_expression} highlights the importance of understanding others' perspectives.
    """
  end
end

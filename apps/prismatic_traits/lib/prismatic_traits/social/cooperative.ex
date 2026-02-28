defmodule PrismaticTraits.Social.Cooperative do
  @moduledoc """
  Cooperative trait implementation representing the inclination towards teamwork, mutual aid, and harmonious interaction.

  This trait reflects a tendency toward collaborative efforts, empathy, and shared goals, influencing behaviors such as conflict resolution and group dynamics.The Cooperative trait embodies a strong propensity for teamwork and mutual support. Individuals with this trait tend to prioritize group harmony, shared objectives, and empathetic communication. It influences behaviors such as conflict resolution, active listening, and collective problem-solving, promoting a positive group atmosphere.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :successful_collaboration}) do
    # Successful collaborations reinforce the cooperative trait, boosting related state aspects.
    %{
      state
      | teamwork_effectiveness: min(1.0, state.teamwork_effectiveness + 0.1),
        group_harmony: min(1.0, state.group_harmony + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_resolution}) do
    # Resolving conflicts successfully enhances the trait, increasing conflict resolution and harmony.
    %{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        group_harmony: min(1.0, state.group_harmony + 0.1)
    }
  end

  def handle_event(state, %{type: :competitive_scenario}) do
    # Competitive scenarios might challenge cooperation, slightly decreasing certain aspects.
    %{
      state
      | teamwork_effectiveness: max(0.2, state.teamwork_effectiveness - 0.1),
        shared_goal_alignment: max(0.2, state.shared_goal_alignment - 0.1)
    }
  end

  def handle_event(state, %{type: :empathetic_interaction}) do
    # Empathetic interactions strengthen communication and empathy aspects of the trait.
    %{
      state
      | empathetic_communication: min(1.0, state.empathetic_communication + 0.1),
        shared_goal_alignment: min(1.0, state.shared_goal_alignment + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _teamwork_effectiveness = Map.get(state, :teamwork_effectiveness, 0.75)
    _group_harmony = Map.get(state, :group_harmony, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _shared_goal_alignment = Map.get(state, :shared_goal_alignment, 0.85)
    _empathetic_communication = Map.get(state, :empathetic_communication, 0.9)

    """
    Express the Cooperative trait by fostering a sense of unity and shared objectives.

    Specifically:
    - Highlight the importance of teamwork and collective achievements
    - Use encouraging and supportive language to promote group cohesion
    - Focus on maintaining group harmony and resolving disagreements peacefully
    - Emphasize empathy and understanding in communication
    - Approach situations with a collaborative mindset, seeking win-win outcomes
    """
  end
end

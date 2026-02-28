defmodule PrismaticTraits.Behavioral.Aggression do
  @moduledoc """
  Aggression trait implementation representing a predisposition toward assertive and confrontational behaviors.

  This trait reflects a tendency toward dominance and assertiveness and influences conflict resolution, competitive drive, and emotional intensity.The Aggression trait represents a tendency towards assertiveness and confrontation. It influences behaviors such as conflict resolution, competitive drive, and emotional intensity. Individuals with this trait may often express themselves through direct and forceful communication.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :confrontational_situation}) do
    # A confrontational situation heightens aggressive tendencies, boosting assertive communication and conflict engagement.
    %{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        conflict_engagement: min(1.0, state.conflict_engagement + 0.15)
    }
  end

  def handle_event(state, %{type: :stressful_event}) do
    # Stressful events increase emotional intensity and can elevate competitive drive as a coping mechanism.
    %{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        competitive_drive: min(1.0, state.competitive_drive + 0.1)
    }
  end

  def handle_event(state, %{type: :calming_influence}) do
    # Calming influences reduce emotional intensity and assertive communication, promoting relaxation.
    %{
      state
      | emotional_intensity: max(0.3, state.emotional_intensity - 0.2),
        assertive_communication: max(0.4, state.assertive_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :teamwork_activity}) do
    # Teamwork activities can temper aggression by redirecting focus towards collaborative goals.
    %{
      state
      | competitive_drive: max(0.3, state.competitive_drive - 0.15),
        conflict_engagement: max(0.4, state.conflict_engagement - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _assertive_communication = Map.get(state, :assertive_communication, 0.75)
    _emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    _conflict_engagement = Map.get(state, :conflict_engagement, 0.7)
    _competitive_drive = Map.get(state, :competitive_drive, 0.65)

    """
    Express aggression by being direct and intense in communication.

    Specifically:
    - Use a firm and confident tone
    - Choose assertive and powerful language
    - Frame challenges as opportunities for assertive action
    - Express emotions vividly and with passion
    - Engage in interactions with a sense of intensity
    """
  end
end

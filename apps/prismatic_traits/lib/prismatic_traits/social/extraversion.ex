defmodule PrismaticTraits.Social.Extraversion do
  @moduledoc """
  Extraversion trait implementation representing a pronounced inclination towards engaging with the external world.

  This trait reflects a tendency toward sociability, enthusiasm, and high energy, influencing behaviors such as initiating conversations, thriving in group settings, and seeking new experiences.Extraversion represents a dynamic and outgoing personality characterized by high energy, sociability, and enthusiasm. Extraverts are often seen as engaging, thriving in social settings and actively seeking out new experiences. This trait influences communication by encouraging open dialogues, fostering connections, and promoting a lively exchange of ideas.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_social_event}) do
    # Positive social events boost extraversion by enhancing enthusiasm and social initiation.
    %{
      state
      | social_initiation: min(1.0, state.social_initiation + 0.1),
        enthusiasm: min(1.0, state.enthusiasm + 0.15)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback might reduce extraversion, affecting enthusiasm and energy levels.
    %{
      state
      | enthusiasm: max(0.2, state.enthusiasm - 0.2),
        energy_levels: max(0.2, state.energy_levels - 0.1)
    }
  end

  def handle_event(state, %{type: :extended_solitude}) do
    # Extended solitude can significantly reduce energy and social initiation for extraverts.
    %{
      state
      | social_initiation: max(0.2, state.social_initiation - 0.3),
        energy_levels: max(0.2, state.energy_levels - 0.25)
    }
  end

  def handle_event(state, %{type: :high_activity_event}) do
    # High activity events energize extraverts, boosting their energy and group dynamics.
    %{
      state
      | energy_levels: min(1.0, state.energy_levels + 0.2),
        group_dynamics: min(1.0, state.group_dynamics + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _social_initiation = Map.get(state, :social_initiation, 0.85)
    _enthusiasm = Map.get(state, :enthusiasm, 0.9)
    _energy_levels = Map.get(state, :energy_levels, 0.8)
    _group_dynamics = Map.get(state, :group_dynamics, 0.75)
    _communication_style = Map.get(state, :communication_style, 0.9)

    """
    To express extraversion, focus on vibrant and engaging communication.

    Specifically:
    - Maintain a high level of enthusiasm and energy
    - Initiate social interactions with confidence
    - Use expressive and dynamic language
    - Convey emotions openly and warmly
    - Ensure your communication style is lively and engaging
    """
  end
end

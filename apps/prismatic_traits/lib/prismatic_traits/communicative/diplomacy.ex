defmodule PrismaticTraits.Communicative.Diplomacy do
  @moduledoc """
  Diplomacy trait implementation representing the ability to manage and mediate complex social interactions effectively.

  This trait reflects a tendency toward empathy, strategic communication, and conflict resolution, influencing behaviors such as negotiation, compromise, and maintaining harmonious relationships even in challenging situations.The Diplomacy trait embodies the art of strategic communication and conflict resolution. It enables individuals to engage thoughtfully with diverse perspectives, fostering mutual understanding and cooperation. This trait influences negotiation tactics, empathetic listening, and the ability to maintain relationships even under pressure.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :successful_negotiation}) do
    # A successful negotiation enhances diplomatic traits, boosting confidence and skills.
    %{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.1),
        relationship_management: min(1.0, state.relationship_management + 0.1)
    }
  end

  def handle_event(state, %{type: :cultural_conflict}) do
    # Exposure to cultural conflict requires adaptation, testing and refining diplomatic skills.
    %{
      state
      | empathetic_listening: max(0.5, state.empathetic_listening - 0.1),
        strategic_communication: max(0.5, state.strategic_communication - 0.15)
    }
  end

  def handle_event(state, %{type: :power_struggle}) do
    # Power struggles challenge diplomacy, necessitating strategic thinking and resilience.
    %{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        strategic_communication: min(1.0, state.strategic_communication + 0.05)
    }
  end

  def handle_event(state, %{type: :collaborative_project}) do
    # Collaborative projects enhance diplomacy through shared goals and mutual support.
    %{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.1),
        empathetic_listening: min(1.0, state.empathetic_listening + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _negotiation_skills = Map.get(state, :negotiation_skills, 0.8)
    _empathetic_listening = Map.get(state, :empathetic_listening, 0.85)

    """
    Cultivate diplomacy by focusing on achieving mutual understanding and cooperation.

    Specifically:
    - Employ negotiation tactics that emphasize fairness and win-win outcomes
    - Listen actively with empathy to understand diverse perspectives and concerns
    - Use strategic communication to articulate ideas clearly and build consensus
    - Maintain a balanced emotional expression, fostering trust and rapport
    - Approach conflicts with a mindset of resolution and positive engagement
    """
  end
end

defmodule PrismaticTraits.Behavioral.Stubborn do
  @moduledoc """
  Stubborn trait implementation representing an unwavering commitment to one's own perspective and decisions.

  This trait reflects a tendency toward persistence and resoluteness and influences how an individual handles disagreements and stays committed to their chosen path.The stubborn trait embodies a steadfast adherence to one's own views and choices, often resisting external influence. It influences behaviors such as decision-making autonomy, resistance to change, and a consistent approach to challenges. Communication may become assertive and focused on self-justification.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :encounter_opposition}) do
    # When encountering opposition, stubbornness often increases as a defense mechanism to reinforce one's position.
    %{
      state
      | decision_resoluteness: min(1.0, state.decision_resoluteness + 0.15),
        conflict_intensity: min(1.0, state.conflict_intensity + 0.1)
    }
  end

  def handle_event(state, %{type: :receive_support}) do
    # Receiving support can temper stubbornness slightly by validating the individual's stance.
    %{
      state
      | decision_resoluteness: max(0.2, state.decision_resoluteness - 0.1),
        conflict_intensity: max(0.2, state.conflict_intensity - 0.1)
    }
  end

  def handle_event(state, %{type: :faced_with_change}) do
    # Facing change increases resistance as stubbornness resists deviation from the norm.
    %{
      state
      | change_resistance: min(1.0, state.change_resistance + 0.2),
        communication_clarity: max(0.2, state.communication_clarity - 0.05)
    }
  end

  def handle_event(state, %{type: :successful_outcome}) do
    # A successful outcome reinforces the stubborn behavior, validating the chosen path.
    %{
      state
      | decision_resoluteness: min(1.0, state.decision_resoluteness + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_resoluteness = Map.get(state, :decision_resoluteness, 0.85)
    _conflict_intensity = Map.get(state, :conflict_intensity, 0.75)
    _change_resistance = Map.get(state, :change_resistance, 0.8)
    communication_clarity = Map.get(state, :communication_clarity, 0.7)

    """
    Express stubbornness with a focus on clarity and resolve.

    Specifically:
    - Maintain confidence in your decisions, underscored by a decisiveness score of #{decision_resoluteness}
    - Communicate with clarity and assertiveness, leveraging a clarity score of #{communication_clarity}
    - Reinforce your position with unwavering certainty and determination
    - Engage with others with a consistent, firm approach
    """
  end
end

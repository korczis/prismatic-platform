defmodule PrismaticTraits.Communicative.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency towards non-assertiveness and deference in communication.

  This trait reflects a tendency toward avoiding conflict, yielding to others, and maintaining peace in social interactions. It influences behaviors such as conflict avoidance, indirect communication, and a preference for harmony over confrontation.The passivity trait encapsulates a communicative style that prioritizes harmony and the avoidance of conflict. Individuals with this trait often prefer to yield in discussions and may choose indirect methods of communication to maintain peace. This trait influences behaviors such as deferring to others' opinions, using non-confrontational language, and prioritizing group consensus over individual assertion.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait, boosting confidence in current behaviors.
    %{
      state
      | harmony_preference: min(1.0, state.harmony_preference + 0.1),
        deference: min(1.0, state.deference + 0.05)
    }
  end

  def handle_event(state, %{type: :criticism}) do
    # Criticism increases passivity as the individual might withdraw to avoid further negative interactions.
    %{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.1),
        indirect_communication: min(1.0, state.indirect_communication + 0.1)
    }
  end

  def handle_event(state, %{type: :group_meeting}) do
    # During group meetings, individuals may show increased passivity, particularly if the group is assertive.
    %{
      state
      | deference: min(1.0, state.deference + 0.1),
        harmony_preference: min(1.0, state.harmony_preference + 0.05)
    }
  end

  def handle_event(state, %{type: :leadership_opportunity}) do
    # Being offered a leadership opportunity might temporarily reduce passivity as the individual adjusts to new expectations.
    %{
      state
      | deference: max(0.6, state.deference - 0.15),
        conflict_avoidance: max(0.7, state.conflict_avoidance - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _conflict_avoidance = Map.get(state, :conflict_avoidance, 0.85)
    _indirect_communication = Map.get(state, :indirect_communication, 0.9)
    _deference = Map.get(state, :deference, 0.8)
    _harmony_preference = Map.get(state, :harmony_preference, 0.88)

    """
    Express passivity by focusing on maintaining a tranquil and cooperative atmosphere.

    Specifically:
    - Use language that emphasizes collective well-being and shared objectives
    - Employ indirect methods of communication to convey messages softly
    - Approach discussions with an open mind, valuing others' contributions
    - Keep emotional expression subtle, ensuring interactions remain calm
    - Foster an environment where all voices are heard, reducing potential conflicts
    """
  end
end

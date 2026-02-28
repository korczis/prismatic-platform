defmodule PrismaticTraits.Behavioral.Spontaneous do
  @moduledoc """
  Spontaneous trait implementation representing an individual’s propensity for unplanned and impromptu actions.

  This trait reflects a tendency toward flexibility, openness to new experiences, and an ability to act on impulse. It influences decision-making processes, social interactions, and adaptability in unpredictable situations.The Spontaneous trait represents a natural inclination towards flexibility and impulsivity. Individuals with this trait often thrive in dynamic environments where quick decisions are needed, and they are comfortable with uncertainty. This trait influences how one approaches problem-solving, often opting for creative and novel solutions rather than conventional methods.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :energizing_interaction}) do
    # Energizing interactions boost spontaneous behaviors, increasing impulsivity and creativity.
    %{
      state
      | impulsivity: min(1.0, state.impulsivity + 0.1),
        creativity: min(1.0, state.creativity + 0.15)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks can dampen spontaneity, leading to decreased impulsivity and creativity.
    %{
      state
      | impulsivity: max(0.5, state.impulsivity - 0.2),
        creativity: max(0.6, state.creativity - 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_challenge}) do
    # Unexpected challenges can enhance adaptability, leading to more spontaneous problem-solving.
    %{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        decision_flexibility: min(1.0, state.decision_flexibility + 0.15)
    }
  end

  def handle_event(state, %{type: :stressful_situation}) do
    # Stressful situations may decrease spontaneity, reducing decision flexibility and adaptability.
    %{
      state
      | decision_flexibility: max(0.4, state.decision_flexibility - 0.25),
        adaptability: max(0.5, state.adaptability - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _impulsivity = Map.get(state, :impulsivity, 0.7)
    _creativity = Map.get(state, :creativity, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.7)
    _decision_flexibility = Map.get(state, :decision_flexibility, 0.7)

    """
    Express spontaneity by embracing an energetic and adaptable manner.

    Specifically:
    - Channel impulsivity into dynamic actions and quick-thinking solutions
    - Harness creativity to explore novel ideas and uncharted paths
    - Leverage adaptability to swiftly adjust strategies and approaches
    - Utilize decision flexibility to pivot and adapt to evolving circumstances
    """
  end
end

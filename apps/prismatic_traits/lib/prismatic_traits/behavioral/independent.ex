defmodule PrismaticTraits.Behavioral.Independent do
  @moduledoc """
  Independent trait implementation representing a strong sense of autonomy and self-reliance.

  This trait reflects a tendency toward self-direction, decision-making autonomy, and influences behaviors such as initiative-taking and personal accountability.The Independent trait embodies a strong preference for autonomy, often manifesting in self-reliant decision-making and minimal reliance on external validation. Individuals with this trait tend to prioritize personal goals and exhibit initiative in pursuing objectives without seeking approval.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the independent trait by validating self-reliant actions
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_motivation: min(1.0, state.self_motivation + 0.05)
    }
  end

  def handle_event(state, %{type: :high_pressure_situation}) do
    # High-pressure situations might require collaboration, slightly reducing independence
    %{
      state
      | initiative: max(0.2, state.initiative - 0.1),
        goal_setting: max(0.2, state.goal_setting - 0.05)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict can cause a temporary retreat or reassessment, slightly reducing independence
    %{
      state
      | decision_making: max(0.3, state.decision_making - 0.15),
        initiative: max(0.3, state.initiative - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _decision_making = Map.get(state, :decision_making, 0.85)
    _initiative = Map.get(state, :initiative, 0.8)
    _self_motivation = Map.get(state, :self_motivation, 0.9)
    _goal_setting = Map.get(state, :goal_setting, 0.75)

    """
    Express independence by emphasizing self-reliance and proactive behavior.

    Specifically:
    - Highlight decisive actions and assertive decision-making
    - Showcase initiatives taken without external prompts
    - Use language that reflects control and self-directed motivation
    - Frame communication with confidence and clarity
    - Approach challenges with an assertive stance, focusing on personal capability
    """
  end
end

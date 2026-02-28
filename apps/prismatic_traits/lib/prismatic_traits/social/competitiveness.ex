defmodule PrismaticTraits.Social.Competitiveness do
  @moduledoc """
  Competitiveness trait implementation representing a pronounced inclination toward outperforming peers and achieving dominance in social settings.

  This trait reflects a tendency toward assertiveness, ambition, and a relentless pursuit of goals and influences behaviors such as rivalry, strategic thinking, and a drive to overcome challenges.Competitiveness represents a strong desire to excel and be recognized for achievements. It influences behaviors like assertiveness, strategic planning, and resilience in the face of challenges. Individuals with a high level of competitiveness often take initiative, set ambitious goals, and show persistence in overcoming obstacles.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :success_event}) do
    # Success events increase competitiveness by boosting confidence and reinforcing the value of assertive behavior
    %{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(state, %{type: :failure_event}) do
    # Failure events might slightly decrease competitiveness due to temporary setbacks or discouragement
    %{
      state
      | risk_taking: max(0.2, state.risk_taking - 0.15),
        assertive_communication: max(0.2, state.assertive_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :challenge_event}) do
    # Challenges stimulate competitive drive, encouraging strategic planning and resilience
    %{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.2),
        resilience: min(1.0, state.resilience + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _goal_setting = Map.get(state, :goal_setting, 0.8)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    _assertive_communication = Map.get(state, :assertive_communication, 0.75)

    """
    Express competitiveness by focusing on achieving excellence and taking initiative.

    Specifically:
    - Set ambitious goals and outline plans to achieve them
    - Take calculated risks to surpass competitors
    - Use assertive communication to convey strength and determination
    - Showcase resilience and adaptability in the face of obstacles
    - Engage in strategic planning to optimize competitive advantage
    """
  end
end

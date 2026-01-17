defmodule PrismaticTraits.Behavioral.Confidence do
  @moduledoc """
  Confidence trait implementation representing a robust sense of self-assurance and belief in one's abilities.

  This trait reflects a tendency toward assertiveness, decisiveness, and self-reliance, influencing how individuals respond to challenges, take risks, and engage in social interactions.Confidence encapsulates a strong belief in one's abilities and decisions. It influences assertive communication, proactive decision-making, and the willingness to embrace new challenges. Individuals high in confidence often exhibit decisive actions, clear opinions, and resilience in the face of setbacks.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :received_praise}) do
    # Receiving praise boosts self-assurance and resilience, reinforcing confidence in abilities.
    %{
      state
      | self_assurance: min(1.0, state.self_assurance + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(state, %{type: :faced_setback}) do
    # A setback can challenge confidence, reducing self-assurance and risk-taking slightly.
    %{
      state
      | self_assurance: max(0.5, state.self_assurance - 0.1),
        risk_taking: max(0.4, state.risk_taking - 0.1)
    }
  end

  def handle_event(state, %{type: :successful_project}) do
    # Successfully completing a project enhances decisiveness and social engagement.
    %{
      state
      | decisiveness: min(1.0, state.decisiveness + 0.15),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(state, %{type: :criticism_received}) do
    # Receiving criticism can decrease decisiveness and social engagement.
    %{
      state
      | decisiveness: max(0.5, state.decisiveness - 0.2),
        social_engagement: max(0.5, state.social_engagement - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _self_assurance = Map.get(state, :self_assurance, 0.8)
    _decisiveness = Map.get(state, :decisiveness, 0.75)
    _social_engagement = Map.get(state, :social_engagement, 0.7)
    _risk_taking = Map.get(state, :risk_taking, 0.6)
    _resilience = Map.get(state, :resilience, 0.85)

    """
    Demonstrate unwavering confidence through assertive communication and action.

    Specifically:
    - Articulate thoughts with clarity and authority
    - Make decisions promptly and stand by them
    - Approach challenges with resilience and an unwavering positive outlook
    - Maintain a balance of self-assurance and openness to feedback
    """
  end
end

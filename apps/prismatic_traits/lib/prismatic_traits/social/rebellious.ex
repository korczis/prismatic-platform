defmodule PrismaticTraits.Social.Rebellious do
  @moduledoc """
  Rebellious trait implementation representing a strong inclination towards defiance and non-conformity.

  This trait reflects a tendency toward challenging the status quo and influences behaviors such as questioning authority, seeking independence, and embracing unconventional approaches.The rebellious trait embodies a strong desire to challenge authority and societal norms. Individuals with this trait often exhibit behaviors characterized by independence, critical thinking, and a preference for alternative solutions. This trait influences communication styles that are direct and often provocative, encouraging dialogue and debate.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :encounter_challenge}) do
    # Facing challenges increases the rebellious drive to push boundaries and resist conformity.
    %{
      state
      | independence_drive: min(1.0, state.independence_drive + 0.1),
        authority_resistance: min(1.0, state.authority_resistance + 0.15)
    }
  end

  def handle_event(state, %{type: :receive_support}) do
    # Receiving support can moderate some rebellious tendencies by providing a sense of validation.
    %{
      state
      | independence_drive: max(0.2, state.independence_drive - 0.1),
        social_challenge: max(0.2, state.social_challenge - 0.05)
    }
  end

  def handle_event(state, %{type: :face_authority}) do
    # Encountering authority can heighten rebellious traits, leading to greater resistance and challenge.
    %{
      state
      | authority_resistance: min(1.0, state.authority_resistance + 0.2),
        social_challenge: min(1.0, state.social_challenge + 0.1)
    }
  end

  def handle_event(state, %{type: :find_innovation}) do
    # Discovering innovative solutions can spur a rebellious individual to further explore non-conventional paths.
    %{
      state
      | innovation_focus: min(1.0, state.innovation_focus + 0.2),
        independence_drive: min(1.0, state.independence_drive + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _independence_drive = Map.get(state, :independence_drive, 0.7)
    _authority_resistance = Map.get(state, :authority_resistance, 0.7)

    """
    Highlight rebellious characteristics through a dynamic and assertive approach.

    Specifically:
    - Emphasize independent thought and self-reliance
    - Challenge established norms with confidence
    - Engage in discussions with a focus on critical evaluation
    - Express emotions with vigor and authenticity
    - Foster an environment of open dialogue and exploration

    Current state suggests a high drive for independence and resistance to authority, guiding interactions towards innovative and bold exchanges.
    """
  end
end

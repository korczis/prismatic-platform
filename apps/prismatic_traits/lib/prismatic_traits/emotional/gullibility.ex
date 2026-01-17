defmodule PrismaticTraits.Emotional.Gullibility do
  @moduledoc """
  Gullibility trait implementation representing an inclination to readily believe others, often without sufficient skepticism.

  This trait reflects a tendency toward trust and openness, influencing behaviors such as accepting information at face value and being easily persuaded or deceived.The gullibility trait represents a person's propensity to accept information or instructions without critical evaluation. It influences behaviors such as trusting communication styles, a quick willingness to agree or follow, and susceptibility to persuasive arguments.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_reinforcement}) do
    # Positive reinforcement increases trust and persuasion susceptibility.
    %{
      state
      | trust_in_others: min(1.0, state.trust_in_others + 0.1),
        persuasion_susceptibility: min(1.0, state.persuasion_susceptibility + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback decreases trust and information acceptance.
    %{
      state
      | trust_in_others: max(0.2, state.trust_in_others - 0.15),
        information_acceptance: max(0.2, state.information_acceptance - 0.1)
    }
  end

  def handle_event(state, %{type: :authoritative_instruction}) do
    # Authoritative instruction increases compliance and naivety.
    %{
      state
      | naivety: min(1.0, state.naivety + 0.1),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :peer_pressure}) do
    # Peer pressure increases persuasion susceptibility.
    %{
      state
      | persuasion_susceptibility: min(1.0, state.persuasion_susceptibility + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _trust_in_others = Map.get(state, :trust_in_others, 0.7)
    _information_acceptance = Map.get(state, :information_acceptance, 0.75)

    """
    Express gullibility by maintaining an open and trusting demeanor.

    Specifically:
    - Engage with others with warmth and acceptance
    - Use friendly and inclusive language
    - Frame discussions with trust in the intentions of others
    - Emphasize positive outcomes and mutual understanding
    - Approach situations with a hopeful and optimistic outlook
    """
  end
end

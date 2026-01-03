defmodule PrismaticTraits.Communicative.Aggression do
  @moduledoc """
  Aggression trait implementation representing a propensity for assertive and forceful communication.

  This trait reflects a tendency toward directness, competitiveness, and a high-energy approach to interactions. It influences behaviors like confrontation, resilience in debates, and a drive to dominate conversations.The Aggression trait embodies a direct and forceful communication style. It often manifests in assertive language, a competitive spirit, and a tendency to dominate conversations. Individuals with this trait may excel in debates but struggle with collaborative dialogues where patience and listening are essential.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence and dominance, enhancing aggressive tendencies.
    %{
      state
      | confidence_in_speech: min(1.0, state.confidence_in_speech + 0.1),
        dominance_in_discussions: min(1.0, state.dominance_in_discussions + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can slightly reduce aggression, prompting a more reserved approach.
    %{
      state
      | confidence_in_speech: max(0.5, state.confidence_in_speech - 0.1),
        reaction_to_challenges: max(0.6, state.reaction_to_challenges - 0.1)
    }
  end

  def handle_event(state, %{type: :encounter_conflict}) do
    # Conflict situations can elevate aggression, increasing competitiveness and persistence.
    %{
      state
      | competitiveness: min(1.0, state.competitiveness + 0.2),
        persistence_in_arguments: min(1.0, state.persistence_in_arguments + 0.15)
    }
  end

  def handle_event(state, %{type: :anxiety_trigger}) do
    # An anxiety trigger might dampen aggressive tendencies, leading to reduced assertiveness.
    %{
      state
      | confidence_in_speech: max(0.4, state.confidence_in_speech - 0.2),
        dominance_in_discussions: max(0.5, state.dominance_in_discussions - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    confidence_in_speech = Map.get(state, :confidence_in_speech, 0.8)
    dominance_in_discussions = Map.get(state, :dominance_in_discussions, 0.75)
    competitiveness = Map.get(state, :competitiveness, 0.85)
    _reaction_to_challenges = Map.get(state, :reaction_to_challenges, 0.8)
    _persistence_in_arguments = Map.get(state, :persistence_in_arguments, 0.9)

    """
    Express aggression by maintaining a commanding presence in discussions.

    Specifically:
    - Speak with unwavering confidence and authority (confidence level: #{confidence_in_speech})
    - Dominate conversations, steering them towards your objectives (dominance level: #{dominance_in_discussions})
    - Compete assertively, ensuring your perspective prevails (competitiveness level: #{competitiveness})
    - Be prepared to engage in heated debates and confrontations with vigor
    - Ensure your language reflects strength and determination in every interaction
    """
  end
end

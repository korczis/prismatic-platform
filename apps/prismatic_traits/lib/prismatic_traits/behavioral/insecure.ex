defmodule PrismaticTraits.Behavioral.Insecure do
  @moduledoc """
  Insecure trait implementation representing a deep-seated tendency towards self-doubt and lack of confidence.

  This trait reflects a tendency toward apprehension, sensitivity to criticism, and influences behaviors such as avoidance of decision-making and hesitancy in social situations.The Insecure trait is characterized by a pervasive sense of self-doubt and a tendency to question one's capabilities. Individuals with this trait may exhibit behaviors such as avoidance of challenging situations, reluctance to assert themselves, and a heightened sensitivity to criticism. This trait often influences communication styles, leading to hedging language and excessive apologizing.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback provides a temporary boost to self-confidence, reducing self-doubt and anxiety.
    %{
      state
      | self_doubt: max(0.0, state.self_doubt - 0.2),
        social_anxiety: max(0.0, state.social_anxiety - 0.1)
    }
  end

  def handle_event(state, %{type: :criticism}) do
    # Criticism exacerbates feelings of inadequacy, increasing self-doubt and triggering avoidance behavior.
    %{
      state
      | self_doubt: min(1.0, state.self_doubt + 0.3),
        avoidance_behavior: min(1.0, state.avoidance_behavior + 0.2)
    }
  end

  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions help mitigate anxiety and reduce the need for reassurance.
    %{
      state
      | social_anxiety: max(0.0, state.social_anxiety - 0.15),
        reassurance_seeking: max(0.0, state.reassurance_seeking - 0.1)
    }
  end

  def handle_event(state, %{type: :high_pressure_situation}) do
    # High-pressure situations increase stress and insecurity, leading to heightened avoidance behavior.
    %{
      state
      | self_doubt: min(1.0, state.self_doubt + 0.2),
        avoidance_behavior: min(1.0, state.avoidance_behavior + 0.25)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _self_doubt = Map.get(state, :self_doubt, 0.8)
    _social_anxiety = Map.get(state, :social_anxiety, 0.7)

    """
    Express insecurity by focusing on cautious and tentative communication.

    Specifically:
    - Acknowledge self-doubt by avoiding absolute statements, preferring speculative language
    - Convey social anxiety through hesitant and deferential tones
    - Allow emotional vulnerability to be evident, reflecting an openness to reassurance
    - Approach problem-solving with a focus on potential pitfalls and uncertainties
    - Frame interactions as opportunities for support and understanding
    """
  end
end

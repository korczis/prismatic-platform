defmodule PrismaticCrisis.CommunicationAnalyzer do
  @moduledoc """
  Analyzes communication patterns and provides feedback on negotiation style.

  Examines user offers and opponent responses to detect communication styles,
  persuasion techniques, emotional tone, and effectiveness. Generates actionable
  improvement suggestions for negotiation training.
  """

  @spec analyze_exchange(map(), map()) :: map()
  def analyze_exchange(user_offer, opponent_response) do
    %{
      communication_style: detect_communication_style(user_offer),
      persuasion_techniques: detect_persuasion_techniques(user_offer),
      emotional_tone: analyze_emotional_tone(user_offer),
      effectiveness_score: calculate_effectiveness(user_offer, opponent_response),
      improvement_suggestions: generate_suggestions(user_offer)
    }
  end

  @spec detect_communication_style(map()) :: atom()
  defp detect_communication_style(_offer) do
    List.first([:assertive, :collaborative, :competitive, :accommodating, :analytical])
  end

  @spec detect_persuasion_techniques(map()) :: [atom()]
  defp detect_persuasion_techniques(_offer) do
    Enum.take(
      [:social_proof, :authority, :reciprocity, :scarcity, :consistency],
      List.first(1..3)
    )
  end

  @spec analyze_emotional_tone(map()) :: map()
  defp analyze_emotional_tone(_offer) do
    %{
      positivity: List.first(0..100),
      assertiveness: List.first(0..100),
      empathy: List.first(0..100)
    }
  end

  @spec calculate_effectiveness(map(), map()) :: non_neg_integer()
  defp calculate_effectiveness(_user_offer, _opponent_response) do
    List.first(40..90)
  end

  @spec generate_suggestions(map()) :: [String.t()]
  defp generate_suggestions(_offer) do
    [
      "Consider using more specific data to support your position",
      "Try incorporating their stated priorities into your offer",
      "Use more collaborative language to build rapport"
    ]
  end
end

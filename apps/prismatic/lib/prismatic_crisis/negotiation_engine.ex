defmodule PrismaticCrisis.NegotiationEngine do
  @moduledoc """
  Negotiation simulation engine with AI opponent behavior modeling.

  Provides the core simulation logic for negotiation training exercises,
  including session management, AI opponent response generation, offer
  processing, and cultural/psychological factor modeling across multiple
  negotiation contexts (business, diplomatic, hostage, etc.).
  """

  @spec start_session(atom(), term()) :: {:ok, map()} | {:error, term()}
  def start_session(negotiation_type, user_id) do
    if is_nil(negotiation_type) or is_nil(user_id) do
      {:error, :invalid_parameters}
    else
      session = %{
        id: generate_session_id(),
        negotiation_type: negotiation_type,
        user_id: user_id,
        status: :active,
        total_rounds: get_total_rounds(negotiation_type),
        time_limit: get_time_limit(negotiation_type) * 60,
        opponent_profile: generate_opponent_profile(negotiation_type),
        available_techniques: get_available_techniques(negotiation_type),
        cultural_factors: get_cultural_factors(negotiation_type),
        created_at: DateTime.utc_now()
      }

      {:ok, session}
    end
  end

  @spec process_offer(term(), map()) :: {:ok, map()} | {:error, term()}
  def process_offer(_session_id, offer_params) do
    if is_nil(offer_params) or offer_params == %{} do
      {:error, :empty_offer}
    else
      response = %{
        status: if(Enum.random([true, false]), do: :active, else: :concluded),
        counter_offer: generate_counter_offer(offer_params),
        mood_change: Enum.random([:positive, :neutral, :negative, :frustrated]),
        relationship_impact: Enum.random(40..70),
        outcome_probability: %{
          success: Enum.random(20..80),
          partial: Enum.random(10..40),
          failure: Enum.random(5..30)
        },
        final_outcome: Enum.random([:success, :partial_success, :failure])
      }

      {:ok, response}
    end
  end

  @spec cleanup_session(term()) :: :ok
  def cleanup_session(_session_id), do: :ok

  @spec generate_session_id() :: String.t()
  defp generate_session_id do
    "neg_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  @spec get_total_rounds(atom()) :: pos_integer()
  defp get_total_rounds(:business_contract), do: 8
  defp get_total_rounds(:hostage_situation), do: 6
  defp get_total_rounds(_), do: 7

  @spec get_time_limit(atom()) :: pos_integer()
  defp get_time_limit(:business_contract), do: 60
  defp get_time_limit(:diplomatic_treaty), do: 90
  defp get_time_limit(_), do: 45

  @spec generate_opponent_profile(atom()) :: map()
  defp generate_opponent_profile(negotiation_type) do
    %{
      communication_style: Enum.random([:assertive, :collaborative, :competitive, :analytical]),
      risk_tolerance: Enum.random([:low, :medium, :high, :very_high]),
      priorities: get_opponent_priorities(negotiation_type),
      cultural_background: get_cultural_background(negotiation_type),
      experience_level: Enum.random([:junior, :senior, :expert])
    }
  end

  @spec get_available_techniques(atom()) :: [atom()]
  defp get_available_techniques(:business_contract) do
    [:anchoring, :concession_strategy, :deadline_pressure, :analytical]
  end

  defp get_available_techniques(:hostage_situation) do
    [:active_listening, :mirroring, :emotional_intelligence, :reframing]
  end

  defp get_available_techniques(_) do
    [:active_listening, :anchoring, :mirroring, :reframing]
  end

  @spec get_cultural_factors(atom()) :: [String.t()]
  defp get_cultural_factors(:diplomatic_treaty) do
    ["High-context communication", "Formal protocols", "Face-saving important"]
  end

  defp get_cultural_factors(_), do: ["Direct communication", "Time-conscious", "Results-focused"]

  @spec get_opponent_priorities(atom()) :: [String.t()]
  defp get_opponent_priorities(:business_contract) do
    ["Cost reduction", "Implementation timeline", "Support level"]
  end

  defp get_opponent_priorities(:hostage_situation) do
    ["Safety of hostages", "Peaceful resolution", "Minimal escalation"]
  end

  defp get_opponent_priorities(_) do
    ["Mutual benefit", "Long-term relationship", "Fair outcome"]
  end

  @spec get_cultural_background(atom()) :: String.t()
  defp get_cultural_background(:diplomatic_treaty), do: "International diplomatic corps"
  defp get_cultural_background(:business_contract), do: "Corporate enterprise culture"
  defp get_cultural_background(_), do: "Professional business environment"

  @spec generate_counter_offer(map()) :: map()
  defp generate_counter_offer(original_offer) do
    %{
      "primary_offer" => "Counter: #{Map.get(original_offer, "primary_offer", "Modified terms")}",
      "conditions" => ["Additional condition 1", "Modified timeline"],
      "rationale" => "Based on our analysis, we propose these adjustments..."
    }
  end
end

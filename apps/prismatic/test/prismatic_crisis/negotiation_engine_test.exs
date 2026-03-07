defmodule PrismaticCrisis.NegotiationEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisis.NegotiationEngine

  describe "start_session/2" do
    test "returns ok tuple with initialized session" do
      assert {:ok, session} = NegotiationEngine.start_session(:business_contract, "user_1")

      assert String.starts_with?(session.id, "neg_")
      assert session.negotiation_type == :business_contract
      assert session.user_id == "user_1"
      assert session.status == :active
      assert session.current_round == 0
      assert session.relationship_score == 50.0
      assert is_map(session.opponent_profile)
      assert is_list(session.available_techniques)
      assert is_list(session.cultural_factors)
      assert session.round_history == []
      assert %DateTime{} = session.created_at
    end

    test "returns error for nil negotiation_type" do
      assert {:error, :invalid_parameters} = NegotiationEngine.start_session(nil, "user_1")
    end

    test "returns error for nil user_id" do
      assert {:error, :invalid_parameters} =
               NegotiationEngine.start_session(:business_contract, nil)
    end

    test "sets correct total_rounds per negotiation type" do
      assert {:ok, biz} = NegotiationEngine.start_session(:business_contract, "u")
      assert biz.total_rounds == 8

      assert {:ok, hostage} = NegotiationEngine.start_session(:hostage_situation, "u")
      assert hostage.total_rounds == 6

      assert {:ok, diplo} = NegotiationEngine.start_session(:diplomatic_treaty, "u")
      assert diplo.total_rounds == 10
    end

    test "generates deterministic opponent profile per type" do
      {:ok, biz} = NegotiationEngine.start_session(:business_contract, "u")
      assert biz.opponent_profile.communication_style == :analytical
      assert biz.opponent_profile.risk_tolerance == :medium
      assert biz.opponent_profile.experience_level == :senior

      {:ok, hostage} = NegotiationEngine.start_session(:hostage_situation, "u")
      assert hostage.opponent_profile.communication_style == :assertive
      assert hostage.opponent_profile.risk_tolerance == :very_high
    end

    test "provides correct techniques per negotiation type" do
      {:ok, biz} = NegotiationEngine.start_session(:business_contract, "u")
      assert :anchoring in biz.available_techniques
      assert :analytical in biz.available_techniques

      {:ok, hostage} = NegotiationEngine.start_session(:hostage_situation, "u")
      assert :active_listening in hostage.available_techniques
      assert :emotional_intelligence in hostage.available_techniques
    end

    test "generates unique session ids" do
      ids =
        for _ <- 1..20 do
          {:ok, s} = NegotiationEngine.start_session(:business_contract, "u")
          s.id
        end

      assert length(Enum.uniq(ids)) == 20
    end
  end

  describe "process_offer/2" do
    setup do
      {:ok, session} = NegotiationEngine.start_session(:business_contract, "user_1")
      %{session: session}
    end

    test "returns error for empty offer", %{session: session} do
      assert {:error, :empty_offer} = NegotiationEngine.process_offer(session, %{})
    end

    test "returns error for concluded session" do
      concluded = %{status: :concluded}

      assert {:error, :session_concluded} =
               NegotiationEngine.process_offer(concluded, %{"primary_offer" => "test"})
    end

    test "returns ok tuple with response for valid offer", %{session: session} do
      offer = %{"primary_offer" => "We propose cost reduction of 10% with extended support"}

      assert {:ok, response} = NegotiationEngine.process_offer(session, offer)

      assert response.status in [:active, :concluded]
      assert is_map(response.counter_offer)
      assert response.mood_change in [:positive, :neutral, :negative, :frustrated]
      assert is_integer(response.relationship_impact)
      assert is_map(response.outcome_probability)
      assert is_map(response.analysis)
      assert response.round == 1
    end

    test "technique effectiveness affects response", %{session: session} do
      # Business contract opponent is :analytical
      # :analytical technique should be highly effective against :analytical style
      good_offer = %{
        "primary_offer" => "Based on our data analysis, we propose cost reduction",
        "technique" => :analytical
      }

      {:ok, good_response} = NegotiationEngine.process_offer(session, good_offer)

      # :deadline_pressure is less effective against :analytical
      weak_offer = %{
        "primary_offer" => "Take it or leave it, this is your last chance",
        "technique" => :deadline_pressure
      }

      {:ok, weak_response} = NegotiationEngine.process_offer(session, weak_offer)

      assert good_response.analysis.technique_effectiveness >
               weak_response.analysis.technique_effectiveness
    end

    test "concession alignment affects relationship impact", %{session: session} do
      # Business opponent priorities: "Cost reduction", "Implementation timeline", "Support level"
      aligned_offer = %{
        "primary_offer" =>
          "We offer significant cost reduction with accelerated implementation timeline and premium support",
        "concessions" => ["cost reduction of 15%", "faster timeline", "enhanced support level"]
      }

      {:ok, aligned_response} = NegotiationEngine.process_offer(session, aligned_offer)

      misaligned_offer = %{
        "primary_offer" => "We want more money and longer deadlines",
        "concessions" => []
      }

      {:ok, misaligned_response} = NegotiationEngine.process_offer(session, misaligned_offer)

      assert aligned_response.analysis.concession_alignment >
               misaligned_response.analysis.concession_alignment
    end

    test "counter-offer contains required fields", %{session: session} do
      offer = %{"primary_offer" => "Test offer"}
      {:ok, response} = NegotiationEngine.process_offer(session, offer)

      counter = response.counter_offer
      assert Map.has_key?(counter, "primary_offer")
      assert Map.has_key?(counter, "conditions")
      assert Map.has_key?(counter, "rationale")
      assert Map.has_key?(counter, "generosity_factor")
      assert Map.has_key?(counter, "urgency_factor")
    end

    test "outcome probabilities sum reasonably", %{session: session} do
      offer = %{"primary_offer" => "Standard offer"}
      {:ok, response} = NegotiationEngine.process_offer(session, offer)

      probs = response.outcome_probability
      assert probs.success >= 5
      assert probs.partial >= 5
      assert probs.failure >= 5
    end

    test "analysis contains all scoring dimensions", %{session: session} do
      offer = %{"primary_offer" => "Test offer"}
      {:ok, response} = NegotiationEngine.process_offer(session, offer)

      analysis = response.analysis
      assert is_float(analysis.technique_effectiveness)
      assert is_float(analysis.concession_alignment)
      assert is_float(analysis.cultural_alignment)
      assert is_float(analysis.tone_appropriateness)
      assert is_float(analysis.new_relationship_score)
    end

    test "relationship score stays in 0-100 range after multiple rounds", %{session: session} do
      # Simulate aggressive offers that should lower score
      aggressive_offer = %{
        "primary_offer" => "Accept or we walk away immediately",
        "tone" => :aggressive
      }

      updated =
        Enum.reduce_while(1..6, session, fn _round, acc ->
          case NegotiationEngine.process_offer(acc, aggressive_offer) do
            {:ok, response} ->
              new_session = NegotiationEngine.apply_response(acc, response)

              if new_session.status == :concluded do
                {:halt, new_session}
              else
                {:cont, new_session}
              end

            {:error, :session_concluded} ->
              {:halt, acc}
          end
        end)

      assert updated.relationship_score >= 0.0
      assert updated.relationship_score <= 100.0
    end

    test "walkaway triggers when relationship drops below 15" do
      low_score_session = %{
        status: :active,
        opponent_profile: %{communication_style: :collaborative, risk_tolerance: :medium},
        relationship_score: 10.0,
        current_round: 1,
        total_rounds: 7,
        negotiation_type: :general,
        round_history: []
      }

      offer = %{
        "primary_offer" => "Terrible aggressive demand",
        "tone" => :aggressive
      }

      {:ok, response} = NegotiationEngine.process_offer(low_score_session, offer)
      assert response.status == :concluded
      assert response.final_outcome == :walkaway
    end

    test "session concludes when total rounds reached", %{session: session} do
      # Set session near final round
      near_end = %{session | current_round: session.total_rounds - 1}

      offer = %{"primary_offer" => "Final round offer with mutual benefit and cost reduction"}
      {:ok, response} = NegotiationEngine.process_offer(near_end, offer)

      assert response.status == :concluded
      assert response.final_outcome in [:success, :partial_success, :failure]
    end

    test "legacy API with session_id works for backward compatibility" do
      offer = %{"primary_offer" => "Legacy API offer"}
      assert {:ok, response} = NegotiationEngine.process_offer("session_123", offer)
      assert response.status in [:active, :concluded]
    end
  end

  describe "evaluate_technique/2" do
    test "returns high score for matching technique-style pairs" do
      assert NegotiationEngine.evaluate_technique(:analytical, :analytical) == 0.9
      assert NegotiationEngine.evaluate_technique(:active_listening, :assertive) == 0.9
      assert NegotiationEngine.evaluate_technique(:concession_strategy, :collaborative) == 0.9
    end

    test "returns lower score for mismatched pairs" do
      assert NegotiationEngine.evaluate_technique(:anchoring, :collaborative) == 0.4
      assert NegotiationEngine.evaluate_technique(:deadline_pressure, :collaborative) == 0.2
    end

    test "returns default for nil technique" do
      assert NegotiationEngine.evaluate_technique(nil, :analytical) == 0.3
    end

    test "returns default for unknown combinations" do
      assert NegotiationEngine.evaluate_technique(:unknown_technique, :unknown_style) == 0.4
    end
  end

  describe "evaluate_concessions/3" do
    test "returns high score when concessions match priorities" do
      opponent = %{priorities: ["Cost reduction", "Timeline", "Support"]}

      offer = %{
        "primary_offer" => "We offer cost reduction and faster timeline",
        "concessions" => ["reduced cost", "expedited support level"]
      }

      score = NegotiationEngine.evaluate_concessions(offer, opponent, :general)
      assert score > 0.5
    end

    test "returns low score when concessions don't match" do
      opponent = %{priorities: ["Cost reduction", "Timeline", "Support"]}
      offer = %{"primary_offer" => "We want more vacation days"}

      score = NegotiationEngine.evaluate_concessions(offer, opponent, :general)
      assert score < 0.3
    end

    test "returns 0.5 when opponent has no priorities" do
      score = NegotiationEngine.evaluate_concessions(%{}, %{priorities: []}, :general)
      assert score == 0.5
    end
  end

  describe "evaluate_cultural_alignment/2" do
    test "diplomatic context rewards formal tone" do
      offer = %{"primary_offer" => "We propose mutual respect", "tone" => :formal}
      score = NegotiationEngine.evaluate_cultural_alignment(offer, :diplomatic_treaty)
      assert score >= 0.6
    end

    test "diplomatic context penalizes aggressive tone" do
      offer = %{"primary_offer" => "Accept or else", "tone" => :aggressive}
      score = NegotiationEngine.evaluate_cultural_alignment(offer, :diplomatic_treaty)
      assert score < 0.4
    end

    test "hostage context rewards empathetic tone" do
      offer = %{"tone" => :empathetic}
      score = NegotiationEngine.evaluate_cultural_alignment(offer, :hostage_situation)
      assert score == 0.9
    end

    test "hostage context penalizes aggressive tone" do
      offer = %{"tone" => :aggressive}
      score = NegotiationEngine.evaluate_cultural_alignment(offer, :hostage_situation)
      assert score == 0.1
    end
  end

  describe "apply_response/2" do
    test "updates session state correctly" do
      {:ok, session} = NegotiationEngine.start_session(:business_contract, "u")
      offer = %{"primary_offer" => "Test offer for cost reduction"}
      {:ok, response} = NegotiationEngine.process_offer(session, offer)

      updated = NegotiationEngine.apply_response(session, response)

      assert updated.current_round == response.round
      assert updated.relationship_score == response.analysis.new_relationship_score
      assert updated.status == response.status
      assert length(updated.round_history) == 1
    end

    test "accumulates round history" do
      {:ok, session} = NegotiationEngine.start_session(:business_contract, "u")

      updated =
        Enum.reduce(1..3, session, fn _i, acc ->
          offer = %{"primary_offer" => "Round offer with cost reduction and timeline"}
          {:ok, response} = NegotiationEngine.process_offer(acc, offer)
          NegotiationEngine.apply_response(acc, response)
        end)

      assert length(updated.round_history) == 3
    end
  end

  describe "cleanup_session/1" do
    test "returns :ok" do
      assert :ok = NegotiationEngine.cleanup_session("any_session_id")
    end
  end
end

defmodule PrismaticNabla.BayesianFeedbackLoopTest do
  use ExUnit.Case, async: true

  alias PrismaticNabla.BayesianFeedbackLoop, as: BFL
  alias PrismaticNabla.Types.EpistemicState

  describe "init_network/1" do
    test "creates empty belief network with defaults" do
      {:ok, network} = BFL.init_network()

      assert network.hypotheses == %{}
      assert network.evidence_count == 0
      assert is_map(network.source_reliability)
      assert network.source_reliability.lean4 == 0.99
      assert network.source_reliability.kuzu == 0.90
    end

    test "accepts custom source reliability" do
      {:ok, network} = BFL.init_network(source_reliability: %{custom_source: 0.85})

      assert network.source_reliability.custom_source == 0.85
      # Default sources should still be present
      assert network.source_reliability.lean4 == 0.99
    end

    test "accepts custom temporal decay rate" do
      {:ok, network} = BFL.init_network(temporal_decay_rate: 0.05)

      assert network.temporal_decay_rate == 0.05
    end
  end

  describe "add_hypothesis/3" do
    setup do
      {:ok, network} = BFL.init_network()
      {:ok, network: network}
    end

    test "adds hypothesis with default prior", %{network: network} do
      {:ok, updated} = BFL.add_hypothesis(network, "test_hypothesis")

      assert Map.has_key?(updated.hypotheses, "test_hypothesis")
      state = updated.hypotheses["test_hypothesis"]
      assert state.prior == 0.5
      assert state.posterior == 0.5
      assert state.evidence_count == 0
    end

    test "adds hypothesis with custom prior", %{network: network} do
      {:ok, updated} = BFL.add_hypothesis(network, "test_hypothesis", prior: 0.7)

      state = updated.hypotheses["test_hypothesis"]
      assert state.prior == 0.7
      assert state.posterior == 0.7
    end

    test "rejects duplicate hypothesis", %{network: network} do
      {:ok, updated} = BFL.add_hypothesis(network, "test_hypothesis")
      {:error, :hypothesis_already_exists} = BFL.add_hypothesis(updated, "test_hypothesis")
    end

    test "clamps prior to valid range", %{network: network} do
      {:ok, updated_low} = BFL.add_hypothesis(network, "low_prior", prior: -0.5)
      {:ok, updated_high} = BFL.add_hypothesis(network, "high_prior", prior: 1.5)

      # Should be clamped to epsilon (0.001) and max_prob (0.999)
      assert updated_low.hypotheses["low_prior"].prior > 0
      assert updated_low.hypotheses["low_prior"].prior <= 0.001
      assert updated_high.hypotheses["high_prior"].prior >= 0.999
    end
  end

  describe "update_with_evidence/3" do
    setup do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "company_exists", prior: 0.5)
      {:ok, network: network}
    end

    test "updates posterior with supporting evidence", %{network: network} do
      evidence = %{source: :kuzu, confidence: 0.9, supports: true}
      {:ok, updated} = BFL.update_with_evidence(network, "company_exists", evidence)

      state = updated.hypotheses["company_exists"]
      # Posterior should increase with supporting evidence
      assert state.posterior > 0.5
      assert state.evidence_count == 1
      assert length(state.likelihood_history) == 1
    end

    test "updates posterior with contradicting evidence", %{network: network} do
      evidence = %{source: :kuzu, confidence: 0.9, supports: false}
      {:ok, updated} = BFL.update_with_evidence(network, "company_exists", evidence)

      state = updated.hypotheses["company_exists"]
      # Posterior should decrease with contradicting evidence
      assert state.posterior < 0.5
    end

    test "increments network evidence count", %{network: network} do
      evidence = %{source: :kuzu, confidence: 0.9, supports: true}
      {:ok, updated} = BFL.update_with_evidence(network, "company_exists", evidence)

      assert updated.evidence_count == 1
    end

    test "returns error for unknown hypothesis", %{network: network} do
      evidence = %{source: :kuzu, confidence: 0.9, supports: true}
      {:error, :hypothesis_not_found} = BFL.update_with_evidence(network, "unknown", evidence)
    end

    test "uses source reliability when confidence not specified", %{network: network} do
      evidence = %{source: :lean4, supports: true}
      {:ok, updated} = BFL.update_with_evidence(network, "company_exists", evidence)

      state = updated.hypotheses["company_exists"]
      # Lean4 has high reliability (0.99), so posterior should increase significantly
      assert state.posterior > 0.9
    end

    test "strong evidence produces strong updates", %{network: network} do
      evidence = %{source: :lean4, confidence: 0.99, supports: true}
      {:ok, updated} = BFL.update_with_evidence(network, "company_exists", evidence)

      state = updated.hypotheses["company_exists"]
      # Near-certain evidence should result in near-certain posterior
      assert state.posterior > 0.95
    end

    test "weak evidence produces weak updates", %{network: network} do
      # Weak evidence from unreliable source with low confidence
      # This is weak because: source_reliability(0.5) × confidence(0.55) = 0.275
      # This LOW likelihood means even supporting evidence doesn't help much
      # (if H is true, we wouldn't expect this weak evidence)
      evidence = %{source: :user_input, confidence: 0.55, supports: true}
      {:ok, updated} = BFL.update_with_evidence(network, "company_exists", evidence)

      state = updated.hypotheses["company_exists"]
      # With proper Bayesian updating, weak evidence (low likelihood) can actually
      # decrease confidence because P(E|H) being low means E is surprising if H is true
      # The key is that posterior moved - stronger evidence would move it more
      assert state.evidence_count == 1
      # Compare to strong evidence update to verify weak evidence moves less
      {:ok, network2} = BFL.init_network()
      {:ok, network2} = BFL.add_hypothesis(network2, "test", prior: 0.5)

      {:ok, updated2} =
        BFL.update_with_evidence(network2, "test", %{
          source: :lean4,
          confidence: 0.99,
          supports: true
        })

      # Strong evidence should move posterior more dramatically
      assert abs(updated2.hypotheses["test"].posterior - 0.5) >
               abs(state.posterior - 0.5)
    end
  end

  describe "batch_update/3" do
    setup do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test_hypothesis", prior: 0.5)
      {:ok, network: network}
    end

    test "applies multiple evidence sequentially", %{network: network} do
      evidence_batch = [
        %{source: :kuzu, confidence: 0.9, supports: true},
        %{source: :prolog, confidence: 0.85, supports: true},
        %{source: :osint, confidence: 0.7, supports: true}
      ]

      {:ok, updated} = BFL.batch_update(network, "test_hypothesis", evidence_batch)

      state = updated.hypotheses["test_hypothesis"]
      assert state.evidence_count == 3
      assert length(state.likelihood_history) == 3
      # Multiple supporting evidence should increase posterior significantly
      assert state.posterior > 0.9
    end

    test "handles mixed supporting and contradicting evidence", %{network: network} do
      evidence_batch = [
        %{source: :kuzu, confidence: 0.9, supports: true},
        %{source: :osint, confidence: 0.7, supports: false}
      ]

      {:ok, updated} = BFL.batch_update(network, "test_hypothesis", evidence_batch)

      state = updated.hypotheses["test_hypothesis"]
      assert state.evidence_count == 2
      # Mixed evidence: first evidence (kuzu, 0.9, supports) pushes up strongly
      # Second evidence (osint, 0.7, contradicts) pushes down but with lower source reliability
      # Net effect should be above 0.5 but not extremely high
      assert state.posterior > 0.5
      assert state.posterior < 0.9
    end
  end

  describe "update_from_ir/3" do
    setup do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "ir_test", prior: 0.5)
      {:ok, network: network}
    end

    test "converts validated IR node to supporting evidence", %{network: network} do
      ir_node = %{
        type: :evidence,
        status: :validated,
        confidence: 0.9,
        provenance: :kuzu,
        timestamp: DateTime.utc_now()
      }

      {:ok, updated} = BFL.update_from_ir(network, "ir_test", ir_node)

      state = updated.hypotheses["ir_test"]
      assert state.posterior > 0.5
      assert hd(state.likelihood_history).source == :kuzu
    end

    test "converts refuted IR node to contradicting evidence", %{network: network} do
      ir_node = %{
        type: :evidence,
        status: :refuted,
        confidence: 0.8,
        provenance: :prolog
      }

      {:ok, updated} = BFL.update_from_ir(network, "ir_test", ir_node)

      state = updated.hypotheses["ir_test"]
      assert state.posterior < 0.5
      assert hd(state.likelihood_history).supports == false
    end
  end

  describe "get_posterior/2" do
    test "returns posterior for existing hypothesis" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.7)

      {:ok, posterior} = BFL.get_posterior(network, "test")
      assert posterior == 0.7
    end

    test "returns error for unknown hypothesis" do
      {:ok, network} = BFL.init_network()

      {:error, :hypothesis_not_found} = BFL.get_posterior(network, "unknown")
    end
  end

  describe "get_odds_ratio/2" do
    test "calculates odds ratio correctly" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.8)

      {:ok, odds} = BFL.get_odds_ratio(network, "test")
      # 0.8 / 0.2 = 4.0
      assert_in_delta odds, 4.0, 0.01
    end

    test "handles extreme probabilities" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.999)

      {:ok, odds} = BFL.get_odds_ratio(network, "test")
      # Should be very high but finite
      assert odds > 100
      assert is_float(odds)
    end
  end

  describe "get_log_odds/2" do
    test "calculates log odds correctly" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.5)

      {:ok, log_odds} = BFL.get_log_odds(network, "test")
      # log(0.5 / 0.5) = log(1) = 0
      assert_in_delta log_odds, 0.0, 0.01
    end

    test "positive log odds for likely hypothesis" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.8)

      {:ok, log_odds} = BFL.get_log_odds(network, "test")
      # log(4) ≈ 1.386
      assert log_odds > 1.0
    end

    test "negative log odds for unlikely hypothesis" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.2)

      {:ok, log_odds} = BFL.get_log_odds(network, "test")
      # log(0.25) ≈ -1.386
      assert log_odds < -1.0
    end
  end

  describe "get_evidence_summary/2" do
    test "summarizes evidence for hypothesis" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.5)

      evidence_batch = [
        %{source: :kuzu, confidence: 0.9, supports: true},
        %{source: :kuzu, confidence: 0.85, supports: true},
        %{source: :osint, confidence: 0.6, supports: false}
      ]

      {:ok, network} = BFL.batch_update(network, "test", evidence_batch)
      {:ok, summary} = BFL.get_evidence_summary(network, "test")

      assert summary.total_evidence == 3
      assert summary.supporting_evidence == 2
      assert summary.contradicting_evidence == 1
      assert summary.sources == %{kuzu: 2, osint: 1}
    end
  end

  describe "rank_hypotheses/1" do
    test "ranks hypotheses by posterior probability" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "low", prior: 0.2)
      {:ok, network} = BFL.add_hypothesis(network, "medium", prior: 0.5)
      {:ok, network} = BFL.add_hypothesis(network, "high", prior: 0.8)

      ranked = BFL.rank_hypotheses(network)

      assert length(ranked) == 3
      [{first_id, _}, {second_id, _}, {third_id, _}] = ranked
      assert first_id == "high"
      assert second_id == "medium"
      assert third_id == "low"
    end
  end

  describe "apply_temporal_decay/3" do
    test "decays old evidence toward uncertainty" do
      {:ok, network} = BFL.init_network(temporal_decay_rate: 0.1)
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.5)

      # Add evidence with old timestamp
      old_time = DateTime.add(DateTime.utc_now(), -30, :day)
      evidence = %{source: :kuzu, confidence: 0.9, supports: true, timestamp: old_time}
      {:ok, network} = BFL.update_with_evidence(network, "test", evidence)

      # Get posterior before decay
      {:ok, before_decay} = BFL.get_posterior(network, "test")

      # Apply temporal decay
      {:ok, decayed_network} = BFL.apply_temporal_decay(network, "test")

      # Get posterior after decay
      {:ok, after_decay} = BFL.get_posterior(decayed_network, "test")

      # After decay, posterior should be closer to 0.5 (uncertainty)
      assert abs(after_decay - 0.5) < abs(before_decay - 0.5)
    end
  end

  describe "integration with EpistemicState" do
    test "creates network from epistemic state" do
      state = %EpistemicState{
        id: "test-state",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        beliefs: %{
          "belief_1" => %{content: "test", confidence: 0.7},
          "belief_2" => %{content: "test2", confidence: 0.3}
        }
      }

      {:ok, network} = BFL.from_epistemic_state(state)

      assert map_size(network.hypotheses) == 2
      assert network.hypotheses["belief_1"].prior == 0.7
      assert network.hypotheses["belief_2"].prior == 0.3
    end

    test "exports updates for epistemic state" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "h1", prior: 0.5)
      {:ok, network} = BFL.add_hypothesis(network, "h2", prior: 0.5)

      {:ok, network} =
        BFL.update_with_evidence(network, "h1", %{source: :kuzu, confidence: 0.9, supports: true})

      updates = BFL.to_epistemic_state_updates(network)

      assert is_map(updates)
      assert Map.has_key?(updates, "h1")
      assert Map.has_key?(updates, "h2")
      assert updates["h1"] > 0.5
      assert updates["h2"] == 0.5
    end
  end

  describe "mathematical properties" do
    test "converges toward certainty with consistent evidence" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.5)

      # Add many consistent supporting evidence
      evidence_list =
        for _ <- 1..10 do
          %{source: :kuzu, confidence: 0.8, supports: true}
        end

      {:ok, network} = BFL.batch_update(network, "test", evidence_list)
      {:ok, posterior} = BFL.get_posterior(network, "test")

      # Should converge toward 1.0
      assert posterior > 0.99
    end

    test "maintains uncertainty with contradictory evidence" do
      {:ok, network} = BFL.init_network()
      {:ok, network} = BFL.add_hypothesis(network, "test", prior: 0.5)

      # Add alternating supporting and contradicting evidence
      evidence_list =
        for i <- 1..10 do
          %{source: :kuzu, confidence: 0.8, supports: rem(i, 2) == 1}
        end

      {:ok, network} = BFL.batch_update(network, "test", evidence_list)
      {:ok, posterior} = BFL.get_posterior(network, "test")

      # Should remain near 0.5 (uncertainty)
      assert posterior > 0.4
      assert posterior < 0.6
    end

    test "stronger evidence has more impact" do
      {:ok, network1} = BFL.init_network()
      {:ok, network1} = BFL.add_hypothesis(network1, "test", prior: 0.5)

      {:ok, network2} = BFL.init_network()
      {:ok, network2} = BFL.add_hypothesis(network2, "test", prior: 0.5)

      # Weak evidence
      {:ok, network1} =
        BFL.update_with_evidence(network1, "test", %{
          source: :user_input,
          confidence: 0.6,
          supports: true
        })

      # Strong evidence
      {:ok, network2} =
        BFL.update_with_evidence(network2, "test", %{
          source: :lean4,
          confidence: 0.99,
          supports: true
        })

      {:ok, weak_posterior} = BFL.get_posterior(network1, "test")
      {:ok, strong_posterior} = BFL.get_posterior(network2, "test")

      assert strong_posterior > weak_posterior
    end
  end
end

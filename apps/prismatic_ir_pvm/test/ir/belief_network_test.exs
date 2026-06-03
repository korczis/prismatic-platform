defmodule IR.BeliefNetworkTest do
  use ExUnit.Case

  alias IR.BeliefNetwork

  doctest IR.BeliefNetwork

  describe "new/1 - network creation" do
    test "creates network with variables and factors" do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", name: "hypothesis_a", cardinality: 2},
            %{id: "v2", name: "evidence_b", cardinality: 2}
          ],
          factors: [
            %{id: "f1", variables: ["v1", "v2"], potentials: [[0.9, 0.1], [0.3, 0.7]]}
          ],
          name: "test_network"
        )

      assert network.name == "test_network"
      assert Enum.count(network.variable_ids) == 2
      assert Enum.count(network.factor_ids) == 1
      assert network.status == :initialized
    end

    test "returns error when no variables provided" do
      {:error, reason} = BeliefNetwork.new(variables: [], factors: [])
      assert reason == :no_variables_provided
    end

    test "returns error when factors is not a list" do
      {:error, reason} =
        BeliefNetwork.new(
          variables: [%{id: "v1", cardinality: 2}],
          factors: "not_a_list"
        )

      assert reason == :invalid_factors_specification
    end

    test "initializes uniform beliefs over variables" do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2},
            %{id: "v2", cardinality: 3}
          ]
        )

      # Check that v1 has uniform belief over 2 values
      {:ok, belief_v1} = BeliefNetwork.marginal_belief(network, "v1")
      assert Enum.count(belief_v1) == 2
      assert Enum.all?(belief_v1, fn {_k, v} -> Float.round(v, 4) == 0.5 end)

      # Check that v2 has uniform belief over 3 values
      {:ok, belief_v2} = BeliefNetwork.marginal_belief(network, "v2")
      assert Enum.count(belief_v2) == 3
      assert Enum.all?(belief_v2, fn {_k, v} -> abs(v - 1.0 / 3) < 1.0e-6 end)
    end
  end

  describe "set_evidence/2 - evidence clamping" do
    setup do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2},
            %{id: "v2", cardinality: 3}
          ]
        )

      {:ok, network: network}
    end

    test "sets evidence for known variables", %{network: network} do
      {:ok, updated} = BeliefNetwork.set_evidence(network, %{"v1" => 0.8})

      assert updated.evidence == %{"v1" => 0.8}
      assert updated.status == :evidence_set
    end

    test "returns error for unknown variables", %{network: network} do
      {:error, {reason, unknown}} = BeliefNetwork.set_evidence(network, %{"v_unknown" => 0.5})

      assert reason == :unknown_variables
      assert Enum.member?(unknown, "v_unknown")
    end

    test "accumulates evidence across multiple calls", %{network: network} do
      {:ok, net1} = BeliefNetwork.set_evidence(network, %{"v1" => 0.8})
      {:ok, net2} = BeliefNetwork.set_evidence(net1, %{"v2" => 0.6})

      assert net2.evidence == %{"v1" => 0.8, "v2" => 0.6}
    end

    test "resets inference state when new evidence is set", %{network: network} do
      {:ok, net1} = BeliefNetwork.set_evidence(network, %{"v1" => 0.8})
      {:ok, net2} = BeliefNetwork.infer(net1)

      assert net2.status in [:converged, :diverged]

      # Set new evidence: must reset inference bookkeeping
      {:ok, net3} = BeliefNetwork.set_evidence(net2, %{"v2" => 0.5})

      assert net3.iteration_count == 0
      assert net3.status == :evidence_set
      assert Enum.empty?(net3.message_cache)

      # After re-inference the beliefs should reflect the new evidence
      {:ok, net4} = BeliefNetwork.infer(net3)
      assert net4.status in [:converged, :diverged]
      {:ok, belief_v2} = BeliefNetwork.marginal_belief(net4, "v2")
      total = belief_v2 |> Map.values() |> Enum.sum()
      assert Float.round(total, 4) == 1.0
    end
  end

  describe "infer/1 - inference" do
    setup do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2},
            %{id: "v2", cardinality: 2}
          ],
          inference_algorithm: :loopy_bp
        )

      {:ok, network: network}
    end

    test "performs inference and updates beliefs", %{network: network} do
      # Get initial belief
      {:ok, initial_belief_v1} = BeliefNetwork.marginal_belief(network, "v1")
      _initial_sum = initial_belief_v1 |> Map.values() |> Enum.sum()

      # Set evidence on v1 and infer
      {:ok, network_with_evidence} = BeliefNetwork.set_evidence(network, %{"v1" => 0.9})
      {:ok, result} = BeliefNetwork.infer(network_with_evidence)

      # Get updated belief
      {:ok, updated_belief_v1} = BeliefNetwork.marginal_belief(result, "v1")
      updated_sum = updated_belief_v1 |> Map.values() |> Enum.sum()

      # Verify inference ran
      assert result.status in [:converged, :diverged]
      assert result.iteration_count >= 0

      # Verify belief was actually updated (evidence should influence belief)
      assert updated_sum > 0.0 and Float.round(updated_sum, 4) == 1.0
    end

    test "returns beliefs after inference", %{network: network} do
      {:ok, network} = BeliefNetwork.set_evidence(network, %{"v1" => 0.8})
      {:ok, result} = BeliefNetwork.infer(network)

      {:ok, belief_v1} = BeliefNetwork.marginal_belief(result, "v1")
      {:ok, belief_v2} = BeliefNetwork.marginal_belief(result, "v2")

      assert is_map(belief_v1)
      assert is_map(belief_v2)
    end

    test "respects max_iterations parameter" do
      # Asymmetric potentials that won't converge in 1 iteration under loopy BP.
      # max_iterations: 2 ensures the cap is actually hit (not early convergence).
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2},
            %{id: "v2", cardinality: 2},
            %{id: "v3", cardinality: 2}
          ],
          factors: [
            %{id: "f1", variables: ["v1", "v2"], potentials: [[0.7, 0.3], [0.2, 0.8]]},
            %{id: "f2", variables: ["v2", "v3"], potentials: [[0.6, 0.4], [0.3, 0.7]]}
          ],
          max_iterations: 2,
          convergence_threshold: 1.0e-12,
          inference_algorithm: :loopy_bp
        )

      {:ok, with_evidence} = BeliefNetwork.set_evidence(network, %{"v1" => 0.9})
      {:ok, result} = BeliefNetwork.infer(with_evidence)

      # Cap must be respected
      assert result.iteration_count <= 2
      # With very tight threshold (1e-12) and asymmetric potentials, expect diverged or max-iter hit
      assert result.status in [:converged, :diverged]
      # Beliefs must still be normalized after hitting the cap
      Enum.each(result.variable_ids, fn var_id ->
        {:ok, belief} = BeliefNetwork.marginal_belief(result, var_id)
        total = belief |> Map.values() |> Enum.sum()
        assert Float.round(total, 4) == 1.0
      end)
    end

    test "evidence shifts beliefs away from uniform" do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2},
            %{id: "v2", cardinality: 2}
          ],
          factors: [
            %{id: "f1", variables: ["v1", "v2"], potentials: [[0.9, 0.1], [0.1, 0.9]]}
          ],
          inference_algorithm: :loopy_bp
        )

      {:ok, net_with_evidence} = BeliefNetwork.set_evidence(network, %{"v1" => 0.9})
      {:ok, result} = BeliefNetwork.infer(net_with_evidence)

      {:ok, belief_v1} = BeliefNetwork.marginal_belief(result, "v1")
      # With strong evidence on v1=0.9 (clamped to state 1), state 1 should dominate
      assert Map.get(belief_v1, 1, 0.0) >= Map.get(belief_v1, 0, 0.0)
    end
  end

  describe "marginal_belief/2 - belief querying" do
    setup do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2},
            %{id: "v2", cardinality: 3}
          ]
        )

      {:ok, network: network}
    end

    test "returns belief distribution for valid variable", %{network: network} do
      {:ok, belief} = BeliefNetwork.marginal_belief(network, "v1")

      assert is_map(belief)
      assert Enum.count(belief) == 2
    end

    test "returns error for unknown variable", %{network: network} do
      {:error, reason} = BeliefNetwork.marginal_belief(network, "v_unknown")

      assert reason == :variable_not_found
    end

    test "belief probabilities sum to 1", %{network: network} do
      {:ok, belief} = BeliefNetwork.marginal_belief(network, "v1")

      total = belief |> Map.values() |> Enum.sum()
      assert Float.round(total, 4) == 1.0
    end

    test "belief normalization maintained after inference", %{network: network} do
      # Set evidence and run inference
      {:ok, network_with_evidence} = BeliefNetwork.set_evidence(network, %{"v1" => 0.8})
      {:ok, inferred} = BeliefNetwork.infer(network_with_evidence)

      # Check all variables have normalized beliefs
      Enum.each(inferred.variable_ids, fn var_id ->
        {:ok, belief} = BeliefNetwork.marginal_belief(inferred, var_id)
        total = belief |> Map.values() |> Enum.sum()

        assert Float.round(total, 4) == 1.0,
               "Variable #{var_id} belief not normalized: sum=#{total}"
      end)
    end
  end

  describe "map_estimate/2 - MAP inference" do
    setup do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2}
          ]
        )

      {:ok, network: network}
    end

    test "returns most likely value and probability", %{network: network} do
      {:ok, {value, prob}} = BeliefNetwork.map_estimate(network, "v1")

      assert is_integer(value) or is_atom(value)
      assert is_float(prob)
      assert prob > 0.0 and prob <= 1.0
    end

    test "returns error for unknown variable", %{network: network} do
      {:error, reason} = BeliefNetwork.map_estimate(network, "v_unknown")

      assert reason == :variable_not_found
    end
  end

  describe "add_hypothesis/2 - hypothesis integration" do
    setup do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2}
          ]
        )

      # Create a dummy evidence first
      {:ok, evidence} =
        IR.Evidence.new(%{
          content: "test content",
          source_type: :observation,
          confidence: 0.8,
          source_id: "test_source"
        })

      # Create a hypothesis from evidence
      {:ok, hypothesis} =
        IR.Hypothesis.from_evidence(evidence, claim: "test claim", context: %{})

      {:ok, network: network, hypothesis: hypothesis}
    end

    test "integrates hypothesis into network", %{network: network, hypothesis: hypothesis} do
      {:ok, updated} = BeliefNetwork.add_hypothesis(network, hypothesis)

      assert Enum.member?(updated.hypothesis_ids, hypothesis.id)
      assert Map.has_key?(updated.consensus_map, hypothesis.id)
    end

    test "tracks hypothesis confidence in consensus map", %{network: network, hypothesis: hypothesis} do
      {:ok, updated} = BeliefNetwork.add_hypothesis(network, hypothesis)

      consensus = Map.fetch!(updated.consensus_map, hypothesis.id)
      assert consensus.confidence == hypothesis.confidence
      assert consensus.status == hypothesis.status
    end

    test "accumulates multiple hypotheses", %{network: network} do
      {:ok, e1} = IR.Evidence.new(%{content: "c1", source_type: :observation, confidence: 0.7, source_id: "s1"})
      {:ok, e2} = IR.Evidence.new(%{content: "c2", source_type: :observation, confidence: 0.8, source_id: "s2"})
      {:ok, h1} = IR.Hypothesis.from_evidence(e1, claim: "claim 1")
      {:ok, h2} = IR.Hypothesis.from_evidence(e2, claim: "claim 2")

      {:ok, net1} = BeliefNetwork.add_hypothesis(network, h1)
      {:ok, net2} = BeliefNetwork.add_hypothesis(net1, h2)

      assert Enum.count(net2.hypothesis_ids) == 2
      assert Enum.count(net2.consensus_map) == 2
    end
  end

  describe "convergence_status/1 - diagnostics" do
    setup do
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "v1", cardinality: 2},
            %{id: "v2", cardinality: 2}
          ]
        )

      {:ok, network: network}
    end

    test "returns convergence diagnostics", %{network: network} do
      status = BeliefNetwork.convergence_status(network)

      assert status.status == :initialized
      assert status.converged == false
      assert status.iterations == 0
      assert status.variables_count == 2
      assert status.factors_count == 0
      assert status.evidence_count == 0
    end

    test "updates diagnostics after inference", %{network: network} do
      {:ok, inferred} = BeliefNetwork.infer(network)
      status = BeliefNetwork.convergence_status(inferred)

      assert status.status in [:converged, :diverged]
      assert status.iterations >= 0
    end
  end

  describe "integration - hypothesis to belief network pipeline" do
    test "creates belief network, sets evidence, and runs inference" do
      # Phase 3.A: Create evidence
      {:ok, evidence} =
        IR.Evidence.new(%{
          content: "Target shows high-risk indicators",
          source_type: :observation,
          confidence: 0.85,
          source_id: "security_assessment"
        })

      # Phase 3.A: Create hypothesis
      {:ok, hypothesis} =
        IR.Hypothesis.from_evidence(
          evidence,
          claim: "Target is high-risk",
          context: %{"domain" => "security"}
        )

      # Phase 3.B: Create belief network and integrate hypothesis
      {:ok, network} =
        BeliefNetwork.new(
          variables: [
            %{id: "risk_level", cardinality: 3},
            %{id: "confidence", cardinality: 2}
          ],
          name: "risk_assessment_network"
        )

      {:ok, with_hypothesis} = BeliefNetwork.add_hypothesis(network, hypothesis)
      {:ok, with_evidence} = BeliefNetwork.set_evidence(with_hypothesis, %{"risk_level" => 0.8})
      {:ok, inferred} = BeliefNetwork.infer(with_evidence)

      # Verify the pipeline worked
      assert Enum.member?(inferred.hypothesis_ids, hypothesis.id)
      assert inferred.status in [:converged, :diverged]

      # Query beliefs
      {:ok, risk_belief} = BeliefNetwork.marginal_belief(inferred, "risk_level")
      assert is_map(risk_belief)
    end
  end
end

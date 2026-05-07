defmodule Sparkline.Perimeter.Evidence.SerializerTest do
  use ExUnit.Case, async: true

  alias Sparkline.Perimeter.Evidence.Types.{Belief, EpistemicState}
  alias Sparkline.Perimeter.Evidence.{Compressor, Replayer, Serializer, Validator}

  describe "evidence chain serialization" do
    test "serializes and deserializes evidence chain correctly" do
      # Create test evidence chain
      evidence_chain = create_test_evidence_chain()

      # Serialize
      assert {:ok, serialized} = Serializer.serialize(evidence_chain)
      assert serialized.format == :msgpack
      assert serialized.version == "1.0.0"
      assert is_binary(serialized.data)
      assert serialized.size_bytes > 0

      # Deserialize
      assert {:ok, deserialized} = Serializer.deserialize(serialized.data)
      assert deserialized.id == evidence_chain.id
      assert length(deserialized.beliefs) == length(evidence_chain.beliefs)
    end

    test "creates forensic snapshot from epistemic state" do
      state = EpistemicState.new(id: "test-state")
      source = "test-source"

      assert {:ok, snapshot} =
               Serializer.create_snapshot(state, source,
                 agent_id: "test-agent",
                 session_id: "test-session"
               )

      assert snapshot.format == :msgpack
      assert is_binary(snapshot.data)
    end

    test "exports evidence for audit with all required fields" do
      evidence_chain = create_test_evidence_chain()

      assert {:ok, audit_export} = Serializer.export_for_audit(evidence_chain)
      assert audit_export.evidence_id == evidence_chain.id
      assert is_map(audit_export.provenance)
      assert is_map(audit_export.summary)
      assert is_list(audit_export.beliefs)
      assert is_map(audit_export.confidence_metrics)
    end

    test "verifies evidence integrity" do
      evidence_chain = create_test_evidence_chain()
      {:ok, serialized} = Serializer.serialize(evidence_chain)

      assert {:ok, integrity} = Serializer.verify_integrity(serialized.data)
      assert integrity.algorithm in [:sha256, :sha3_256, :blake2b]
      assert is_binary(integrity.checksum)
    end

    test "creates merkle tree for multiple evidence chains" do
      chains = [
        create_test_evidence_chain("chain1"),
        create_test_evidence_chain("chain2"),
        create_test_evidence_chain("chain3")
      ]

      assert {:ok, merkle_root} = Serializer.create_merkle_tree(chains)
      assert is_binary(merkle_root)
      # SHA256 hash size
      assert byte_size(merkle_root) == 32
    end
  end

  describe "evidence compression" do
    test "compresses large evidence data" do
      # 100KB of random data
      large_data = :crypto.strong_rand_bytes(100_000)

      assert {:ok, _compressed, result} = Compressor.compress(large_data)
      assert result.original_size == 100_000
      assert result.compressed_size < result.original_size
      assert result.compression_ratio > 1.0
      assert result.algorithm in [:zlib, :brotli, :zstd, :lz4, :snappy]
    end

    test "analyzes compression characteristics" do
      data = create_test_evidence_chain() |> :erlang.term_to_binary()

      assert {:ok, analysis} = Compressor.analyze_compression(data)
      assert is_number(analysis.entropy)
      assert analysis.entropy >= 0.0 and analysis.entropy <= 1.0
      assert is_atom(analysis.recommended_algorithm)
      assert is_boolean(analysis.contains_temporal)
    end

    test "batch compresses multiple chains" do
      chains = for i <- 1..5, do: create_test_evidence_chain("chain#{i}")

      assert {:ok, compressed_chains, stats} = Compressor.batch_compress(chains)
      assert length(compressed_chains) == 5
      assert stats.total_compressed < stats.total_original
      assert stats.chains_processed == 5
    end
  end

  describe "evidence replay" do
    test "replays evidence chain from serialized data" do
      evidence_chain = create_test_evidence_chain()
      {:ok, serialized} = Serializer.serialize(evidence_chain)

      assert {:ok, replay_result} = Replayer.replay(serialized.data)
      assert is_map(replay_result.state)
      assert is_list(replay_result.timeline)
      assert is_map(replay_result.statistics)
    end

    test "replays to specific point in time" do
      evidence_chain = create_test_evidence_chain()
      {:ok, serialized} = Serializer.serialize(evidence_chain)

      target_time = DateTime.add(DateTime.utc_now(), -3600, :second)

      assert {:ok, state} = Replayer.replay_to_point(serialized.data, target_time)
      assert %EpistemicState{} = state
    end

    test "creates audit trail from replay" do
      evidence_chain = create_test_evidence_chain()
      {:ok, serialized} = Serializer.serialize(evidence_chain)

      assert {:ok, audit_trail} = Replayer.create_audit_trail(serialized.data)
      assert audit_trail.evidence_id == evidence_chain.id
      assert is_list(audit_trail.timeline_events)
      assert is_list(audit_trail.belief_evolution)
      assert is_map(audit_trail.integrity_verification)
    end
  end

  describe "evidence validation" do
    test "validates evidence chain comprehensively" do
      evidence_chain = create_test_evidence_chain()
      {:ok, serialized} = Serializer.serialize(evidence_chain)

      assert {:ok, validation} = Validator.validate(serialized.data)
      assert is_boolean(validation.valid)
      assert is_float(validation.score)
      assert is_list(validation.checks)
      assert is_list(validation.errors)
      assert is_list(validation.warnings)
    end

    test "validates for regulatory compliance" do
      evidence_chain = create_test_evidence_chain()

      # Test GDPR compliance
      assert {:ok, gdpr_result} = Validator.validate_compliance(evidence_chain, :gdpr)
      assert is_map(gdpr_result)

      # Test SOX compliance
      assert {:ok, sox_result} = Validator.validate_compliance(evidence_chain, :sox)
      assert is_map(sox_result)
    end

    test "performs differential validation between chains" do
      chain1 = create_test_evidence_chain("chain1")
      chain2 = create_test_evidence_chain("chain2")

      assert {:ok, diff} =
               Validator.validate_diff(
                 :erlang.term_to_binary(chain1),
                 :erlang.term_to_binary(chain2)
               )

      assert is_number(diff.score_delta)
      assert is_list(diff.new_errors)
      assert is_list(diff.resolved_errors)
      assert is_boolean(diff.overall_improvement)
    end
  end

  # Helper function to create test evidence chain
  defp create_test_evidence_chain(id \\ nil) do
    now = DateTime.utc_now()

    beliefs =
      for i <- 1..5 do
        %Belief{
          id: "belief-#{i}",
          content: "Test belief #{i}",
          level: rem(i, 3) + 1,
          type: :factual,
          confidence: 0.5 + i * 0.1,
          supporting_signals: [],
          contradicting_signals: [],
          derived_from: [],
          timestamp: DateTime.add(now, -i * 3600, :second),
          last_updated: now,
          metadata: %{}
        }
      end

    epistemic_state = %EpistemicState{
      id: id || "test-state-#{:rand.uniform(1000)}",
      created_at: now,
      updated_at: now,
      beliefs: Map.new(beliefs, &{&1.id, &1}),
      contradictions: [
        %{
          belief_a: "belief-1",
          belief_b: "belief-2",
          severity: :medium,
          detected_at: now,
          context: %{}
        }
      ],
      uncertainties: [],
      absences: [],
      level_states: %{},
      consciousness_indicators: %{},
      attractor_class: :stable,
      convergence_score: 0.85,
      stability_score: 0.92,
      recursion_depth: 3,
      metadata: %{}
    }

    %{
      id: id || "evidence-#{:rand.uniform(1000)}",
      version: "1.0.0",
      timestamp: now,
      epistemic_state: epistemic_state,
      beliefs: beliefs,
      signals: [],
      provenance: %{
        source: "test",
        agent_id: "test-agent",
        session_id: "test-session",
        context: %{},
        integrity: %{
          algorithm: :sha256,
          checksum: :crypto.hash(:sha256, "test"),
          merkle_root: nil,
          signature: nil
        }
      },
      metadata: %{}
    }
  end
end

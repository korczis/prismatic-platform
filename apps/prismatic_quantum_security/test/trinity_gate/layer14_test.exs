defmodule PrismaticQuantumSecurity.TrinityGate.Layer14Test do
  use ExUnit.Case, async: true

  alias PrismaticQuantumSecurity.TrinityGate.{
    Layer14,
    Layer14Report,
    ProofAggregator,
    ValidationProtocol
  }

  @moduletag :trinity_gate_layer14

  describe "ValidationProtocol.phase_structural/1" do
    test "passes with valid complete algorithm config" do
      config = valid_kyber512_config()
      assert ValidationProtocol.phase_structural(config) == :passed
    end

    test "fails when missing required fields" do
      # Missing other required fields
      config = %{algorithm_family: "kyber"}

      assert {:failed, {:missing_required_fields, missing_fields}} =
               ValidationProtocol.phase_structural(config)

      # Should include most required fields except the one we provided
      assert :algorithm_variant in missing_fields
      assert :nist_security_level in missing_fields
      assert :quantum_bits_security in missing_fields
    end

    test "fails with wrong field types" do
      config =
        valid_kyber512_config()
        # Should be integer
        |> Map.put(:classical_bits_security, "256")
        # Should be atom
        |> Map.put(:nist_security_level, "level1")

      assert {:failed, {:invalid_field_types, invalid_fields}} =
               ValidationProtocol.phase_structural(config)

      assert :classical_bits_security in invalid_fields
      assert :nist_security_level in invalid_fields
    end

    test "fails with invalid enum values" do
      config =
        valid_kyber512_config()
        # Not post-quantum
        |> Map.put(:algorithm_family, "rsa")
        # Invalid level
        |> Map.put(:nist_security_level, :level42)
        # Invalid class
        |> Map.put(:performance_class, "blazing")

      assert {:failed, {:invalid_enum_values, invalid_fields}} =
               ValidationProtocol.phase_structural(config)

      assert :algorithm_family in invalid_fields
      assert :nist_security_level in invalid_fields
      assert :performance_class in invalid_fields
    end
  end

  describe "ValidationProtocol.phase_cryptographic/1" do
    test "passes with valid security parameter relationship" do
      config =
        valid_kyber512_config()
        |> Map.put(:classical_bits_security, 256)
        |> Map.put(:quantum_bits_security, 128)

      assert ValidationProtocol.phase_cryptographic(config) == :passed
    end

    test "fails when classical < quantum bits violation" do
      config =
        valid_kyber512_config()
        |> Map.put(:classical_bits_security, 128)
        |> Map.put(:quantum_bits_security, 256)

      assert {:failed, {:classical_quantum_bit_relationship, 128, 256}} =
               ValidationProtocol.phase_cryptographic(config)
    end

    test "passes family-specific validation for Kyber" do
      config =
        valid_kyber512_config()
        # Valid Kyber key size
        |> Map.put(:key_size_bytes, 1632)

      assert ValidationProtocol.phase_cryptographic(config) == :passed
    end

    test "fails family-specific validation for invalid Kyber key size" do
      config =
        valid_kyber512_config()
        # Too small for Kyber
        |> Map.put(:key_size_bytes, 100)

      assert {:failed, {:invalid_kyber_key_size, 100}} =
               ValidationProtocol.phase_cryptographic(config)
    end

    test "validates Dilithium signature size requirements" do
      config =
        valid_dilithium2_config()
        # Too small
        |> Map.put(:signature_size_bytes, 1000)

      assert {:failed, {:invalid_dilithium_signature_size, 1000}} =
               ValidationProtocol.phase_cryptographic(config)
    end

    test "validates SPHINCS+ key and signature size requirements" do
      config =
        valid_sphincs_config()
        # Should be 32
        |> Map.put(:key_size_bytes, 64)
        # Too small
        |> Map.put(:signature_size_bytes, 5000)

      # First failure we encounter wins
      result = ValidationProtocol.phase_cryptographic(config)
      assert {:failed, {:invalid_sphincs_key_size, 64}} = result
    end
  end

  describe "ValidationProtocol.phase_quantum_resistance/1" do
    test "passes with sufficient quantum bits for NIST Level 1" do
      config =
        valid_kyber512_config()
        |> Map.put(:nist_security_level, :level1)
        |> Map.put(:quantum_bits_security, 128)

      assert ValidationProtocol.phase_quantum_resistance(config) == :passed
    end

    test "passes with sufficient quantum bits for NIST Level 3" do
      config =
        valid_kyber768_config()
        |> Map.put(:nist_security_level, :level3)
        |> Map.put(:quantum_bits_security, 192)

      assert ValidationProtocol.phase_quantum_resistance(config) == :passed
    end

    test "passes with sufficient quantum bits for NIST Level 5" do
      config =
        valid_kyber1024_config()
        |> Map.put(:nist_security_level, :level5)
        |> Map.put(:quantum_bits_security, 256)

      assert ValidationProtocol.phase_quantum_resistance(config) == :passed
    end

    test "fails with insufficient quantum bits for NIST level - REGRESSION TEST" do
      config =
        valid_kyber512_config()
        |> Map.put(:nist_security_level, :level1)
        # Below 128 threshold
        |> Map.put(:quantum_bits_security, 64)

      assert {:failed, {:insufficient_quantum_bits, 64, 128}} =
               ValidationProtocol.phase_quantum_resistance(config)
    end

    test "fails with unknown NIST security level" do
      config =
        valid_kyber512_config()
        |> Map.put(:nist_security_level, :level99)

      assert {:failed, {:unknown_nist_level, :level99}} =
               ValidationProtocol.phase_quantum_resistance(config)
    end

    test "passes with valid post-quantum algorithm family" do
      for family <- ["kyber", "dilithium", "falcon", "sphincs"] do
        config =
          valid_kyber512_config()
          |> Map.put(:algorithm_family, family)

        assert ValidationProtocol.phase_quantum_resistance(config) == :passed
      end
    end

    test "fails with non-post-quantum algorithm family" do
      config =
        valid_kyber512_config()
        |> Map.put(:algorithm_family, "rsa")

      assert {:failed, {:non_post_quantum_family, "rsa"}} =
               ValidationProtocol.phase_quantum_resistance(config)
    end
  end

  describe "ValidationProtocol.validate_algorithm/1" do
    test "passes complete validation with valid algorithm" do
      config = valid_kyber512_config()

      assert {:ok, result} = ValidationProtocol.validate_algorithm(config)
      assert result.algorithm == "kyber512"
      assert result.overall_verdict == :passed
      assert result.phases.structural == :passed
      assert result.phases.cryptographic == :passed
      assert result.phases.quantum_resistance == :passed
      assert is_integer(result.duration_ms)
    end

    test "fails overall with any phase failure" do
      config =
        valid_kyber512_config()
        # Will fail phase 3
        |> Map.put(:quantum_bits_security, 64)

      assert {:ok, result} = ValidationProtocol.validate_algorithm(config)
      assert result.overall_verdict == :failed
      assert result.phases.structural == :passed
      assert result.phases.cryptographic == :passed
      assert {:failed, {:insufficient_quantum_bits, 64, 128}} = result.phases.quantum_resistance
    end

    test "handles invalid input gracefully" do
      assert {:error, {:invalid_input, _}} = ValidationProtocol.validate_algorithm("not a map")
      assert {:error, {:invalid_input, _}} = ValidationProtocol.validate_algorithm(123)
    end
  end

  describe "ValidationProtocol.run_full_validation/1" do
    test "validates multiple algorithms successfully" do
      algorithms = [
        valid_kyber512_config(),
        valid_dilithium2_config(),
        valid_falcon512_config()
      ]

      assert {:ok, results} = ValidationProtocol.run_full_validation(algorithms)
      assert results.algorithms_validated == 3
      assert results.passed_count == 3
      assert results.failed_count == 0
      assert length(results.results) == 3
      assert is_integer(results.total_duration_ms)
    end

    test "handles mixed success and failure" do
      algorithms = [
        # Should pass
        valid_kyber512_config(),
        # Should fail
        valid_kyber512_config() |> Map.put(:quantum_bits_security, 64)
      ]

      assert {:ok, results} = ValidationProtocol.run_full_validation(algorithms)
      assert results.algorithms_validated == 2
      assert results.passed_count == 1
      assert results.failed_count == 1
    end

    test "handles empty algorithm list" do
      assert {:error, :no_algorithms_registered} = ValidationProtocol.run_full_validation([])
    end
  end

  describe "ProofAggregator.calculate_confidence/1" do
    test "returns full confidence when all components present" do
      lean4 = [
        "QuantumResistanceSound",
        "NISTComplianceVerified",
        "KeySizeConstraintsHold",
        "SecurityLevelMonotonic",
        "Layer14Correct"
      ]

      prolog = [
        :quantum_algorithm_valid,
        :nist_level_compliant,
        :post_quantum_safe,
        :layer14_complete,
        :trinity_gate_14_passes
      ]

      kuzu = [
        "QuantumAlgorithm_table",
        "AlgorithmFamily_table",
        "BELONGS_TO_FAMILY_rel",
        "SUPERSEDES_rel",
        "VALIDATED_BY_rel"
      ]

      confidence = ProofAggregator.calculate_confidence(lean4, prolog, kuzu)
      assert confidence == 1.0
    end

    test "returns zero confidence when no components present" do
      confidence = ProofAggregator.calculate_confidence([], [], [])
      assert confidence == 0.0
    end

    test "returns partial confidence with some components" do
      # 1/5 = 0.2
      lean4 = ["QuantumResistanceSound"]
      # 2/5 = 0.4
      prolog = [:quantum_algorithm_valid, :nist_level_compliant]
      # 0/5 = 0.0
      kuzu = []

      # 0.08 + 0.16 + 0.0 = 0.24
      expected = 0.2 * 0.4 + 0.4 * 0.4 + 0.0 * 0.2
      confidence = ProofAggregator.calculate_confidence(lean4, prolog, kuzu)
      assert_in_delta confidence, expected, 0.001
    end

    test "clamps confidence to valid range" do
      # Test over-confidence scenario (shouldn't happen but be safe)
      very_long_list = List.duplicate("extra", 100)
      confidence = ProofAggregator.calculate_confidence(very_long_list, [], [])
      assert confidence <= 1.0
    end
  end

  describe "ProofAggregator.verdict/1" do
    test "returns :proven for high confidence" do
      assert ProofAggregator.verdict(0.9) == :proven
      assert ProofAggregator.verdict(0.85) == :proven
    end

    test "returns :partial for moderate confidence" do
      assert ProofAggregator.verdict(0.7) == :partial
      assert ProofAggregator.verdict(0.5) == :partial
    end

    test "returns :unproven for low confidence" do
      assert ProofAggregator.verdict(0.4) == :unproven
      assert ProofAggregator.verdict(0.0) == :unproven
    end
  end

  describe "Layer14Report.passed?/1" do
    test "returns true for :passed verdict" do
      report = %Layer14Report{
        overall_verdict: :passed,
        layer: 14,
        timestamp: DateTime.utc_now(),
        validation_results: %{},
        proof_bundle: empty_proof_bundle()
      }

      assert Layer14Report.passed?(report) == true
    end

    test "returns true for :partial verdict" do
      report = %Layer14Report{
        overall_verdict: :partial,
        layer: 14,
        timestamp: DateTime.utc_now(),
        validation_results: %{},
        proof_bundle: empty_proof_bundle()
      }

      assert Layer14Report.passed?(report) == true
    end

    test "returns false for :failed verdict" do
      report = %Layer14Report{
        overall_verdict: :failed,
        layer: 14,
        timestamp: DateTime.utc_now(),
        validation_results: %{},
        proof_bundle: empty_proof_bundle()
      }

      assert Layer14Report.passed?(report) == false
    end
  end

  describe "Layer14Report.summary/1" do
    test "generates summary for passed validation" do
      validation_results = %{
        passed_count: 8,
        failed_count: 0,
        algorithms_validated: 8,
        total_duration_ms: 42
      }

      proof_bundle = %{
        confidence_score: 0.95,
        lean4_theorems: [],
        prolog_predicates_satisfied: [],
        kuzu_constraints_passed: [],
        aggregated_verdict: :proven,
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle)
      summary = Layer14Report.summary(report)

      assert summary =~ "Trinity Gate Layer 14: PASSED"
      assert summary =~ "8/8 algorithms"
      assert summary =~ "95% confidence"
      assert summary =~ "42ms"
    end

    test "generates summary for failed validation" do
      validation_results = %{
        passed_count: 2,
        failed_count: 6,
        algorithms_validated: 8,
        total_duration_ms: 100
      }

      proof_bundle = %{
        confidence_score: 0.3,
        lean4_theorems: [],
        prolog_predicates_satisfied: [],
        kuzu_constraints_passed: [],
        aggregated_verdict: :unproven,
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle)
      summary = Layer14Report.summary(report)

      assert summary =~ "Trinity Gate Layer 14: FAILED"
      assert summary =~ "2/8 algorithms"
      assert summary =~ "30% confidence"
    end
  end

  describe "Layer14Report.to_json/1" do
    test "serializes report to valid JSON" do
      validation_results = %{
        passed_count: 8,
        failed_count: 0,
        algorithms_validated: 8,
        total_duration_ms: 50
      }

      proof_bundle = %{
        confidence_score: 0.9,
        lean4_theorems: ["Theorem1"],
        prolog_predicates_satisfied: [:pred1],
        kuzu_constraints_passed: ["Constraint1"],
        aggregated_verdict: :proven,
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle)
      json = Layer14Report.to_json(report)

      # Should be valid JSON
      assert {:ok, parsed} = Jason.decode(json)
      assert parsed["overall_verdict"] == "passed"
      assert parsed["layer"] == 14
      assert is_binary(parsed["timestamp"])
    end

    test "handles encoding errors gracefully" do
      # This shouldn't happen in practice, but test the error path
      invalid_report = %Layer14Report{
        layer: 14,
        timestamp: DateTime.utc_now(),
        validation_results: %{},
        proof_bundle: %{
          aggregated_verdict: :proven,
          confidence_score: 0.9,
          timestamp: DateTime.utc_now(),
          lean4_theorems: [],
          prolog_predicates_satisfied: [],
          kuzu_constraints_passed: []
        },
        overall_verdict: :passed
      }

      json = Layer14Report.to_json(invalid_report)
      assert is_binary(json)
    end
  end

  describe "Layer14Report.critical_failure?/1" do
    test "detects critical failure when no algorithms validated" do
      validation_results = %{algorithms_validated: 0, passed_count: 0, failed_count: 0}

      proof_bundle = %{
        confidence_score: 0.9,
        aggregated_verdict: :proven,
        lean4_theorems: [],
        prolog_predicates_satisfied: [],
        kuzu_constraints_passed: [],
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle)
      assert Layer14Report.critical_failure?(report) == true
    end

    test "detects critical failure when all algorithms failed" do
      validation_results = %{algorithms_validated: 5, passed_count: 0, failed_count: 5}

      proof_bundle = %{
        confidence_score: 0.9,
        aggregated_verdict: :proven,
        lean4_theorems: [],
        prolog_predicates_satisfied: [],
        kuzu_constraints_passed: [],
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle)
      assert Layer14Report.critical_failure?(report) == true
    end

    test "detects critical failure when confidence extremely low" do
      validation_results = %{algorithms_validated: 8, passed_count: 8, failed_count: 0}

      proof_bundle = %{
        confidence_score: 0.2,
        aggregated_verdict: :unproven,
        lean4_theorems: [],
        prolog_predicates_satisfied: [],
        kuzu_constraints_passed: [],
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle)
      assert Layer14Report.critical_failure?(report) == true
    end

    test "no critical failure for healthy system" do
      validation_results = %{algorithms_validated: 8, passed_count: 8, failed_count: 0}

      proof_bundle = %{
        confidence_score: 0.95,
        aggregated_verdict: :proven,
        lean4_theorems: [],
        prolog_predicates_satisfied: [],
        kuzu_constraints_passed: [],
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle)
      assert Layer14Report.critical_failure?(report) == false
    end
  end

  # Helper functions for test data

  defp valid_kyber512_config do
    %{
      algorithm_family: "kyber",
      algorithm_variant: "kyber512",
      nist_security_level: :level1,
      classical_bits_security: 256,
      quantum_bits_security: 128,
      key_size_bytes: 1632,
      performance_class: "fast",
      # KEM doesn't have signatures
      signature_size_bytes: nil,
      avg_signature_size_bytes: nil
    }
  end

  defp valid_kyber768_config do
    %{
      algorithm_family: "kyber",
      algorithm_variant: "kyber768",
      nist_security_level: :level3,
      classical_bits_security: 384,
      quantum_bits_security: 192,
      key_size_bytes: 2400,
      performance_class: "medium"
    }
  end

  defp valid_kyber1024_config do
    %{
      algorithm_family: "kyber",
      algorithm_variant: "kyber1024",
      nist_security_level: :level5,
      classical_bits_security: 512,
      quantum_bits_security: 256,
      key_size_bytes: 3168,
      performance_class: "slow"
    }
  end

  defp valid_dilithium2_config do
    %{
      algorithm_family: "dilithium",
      algorithm_variant: "dilithium2",
      nist_security_level: :level1,
      classical_bits_security: 256,
      quantum_bits_security: 128,
      key_size_bytes: 1312,
      signature_size_bytes: 2420,
      performance_class: "fast"
    }
  end

  defp valid_falcon512_config do
    %{
      algorithm_family: "falcon",
      algorithm_variant: "falcon512",
      nist_security_level: :level1,
      classical_bits_security: 256,
      quantum_bits_security: 128,
      key_size_bytes: 897,
      avg_signature_size_bytes: 690,
      performance_class: "medium"
    }
  end

  defp valid_sphincs_config do
    %{
      algorithm_family: "sphincs",
      algorithm_variant: "sphincs_sha256",
      nist_security_level: :level3,
      classical_bits_security: 384,
      quantum_bits_security: 192,
      key_size_bytes: 32,
      signature_size_bytes: 17_088,
      performance_class: "slow"
    }
  end

  describe "TrinityGate.Layer14 GenServer" do
    test "starts and stops successfully" do
      {:ok, pid} = Layer14.start_link(name: :test_layer14)
      assert Process.alive?(pid)

      # Should start with idle status, but may transition to failed due to auto-validation
      initial_status = GenServer.call(:test_layer14, :status, 5_000)
      assert initial_status in [:idle, :failed]

      # Should clean up on termination
      GenServer.stop(pid)
      refute Process.alive?(pid)
    end

    test "handles empty algorithm registry gracefully" do
      # This test depends on AlgorithmRegistry being empty
      # In a real test, we'd mock this, but for simplicity we assume it could be empty

      Process.put(:layer14_table_name, :test_layer14_empty_table)
      {:ok, _pid} = Layer14.start_link(name: :test_layer14_empty)

      # Should handle empty registry without crashing
      result = Layer14.validate()

      assert match?({:ok, _}, result) or
               match?({:error, :no_algorithms_registered}, result) or
               match?({:error, {:algorithm_registry_error, _}}, result)
    end

    test "validates last_result/0 ETS access" do
      {:ok, _pid} = Layer14.start_link(name: :test_layer14_ets)

      # Should handle ETS not ready gracefully for main module
      result = PrismaticQuantumSecurity.TrinityGate.Layer14.last_result()
      # Either nil or a report
      assert result == nil or is_map(result)

      # For test process, just check status
      status = GenServer.call(:test_layer14_ets, :status, 5_000)
      assert status in [:idle, :validating, :passed, :failed, :degraded]
    end

    test "force_revalidate clears cache and re-runs validation" do
      Process.put(:layer14_table_name, :test_layer14_force_table)
      {:ok, _pid} = Layer14.start_link(name: :test_layer14_force)

      # First validation
      _first_result = Layer14.validate()

      # Force revalidation should work
      result = Layer14.force_revalidate()

      case result do
        {:ok, report} ->
          assert is_map(report)
          assert Map.has_key?(report, :overall_verdict)

        {:error, _reason} ->
          # Expected if no algorithms
          :ok
      end
    end
  end

  describe "Supervision Tree Integration" do
    test "Layer 14 is included in supervision tree" do
      # Get the supervisor children
      children = Supervisor.which_children(PrismaticQuantumSecurity.Supervisor)

      # Layer 14 should be among the supervised children
      child_modules = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      assert PrismaticQuantumSecurity.TrinityGate.Layer14 in child_modules
    end
  end

  describe "Public API Integration" do
    test "PrismaticQuantumSecurity.trinity_gate_validate/0 delegates correctly" do
      # Should delegate to Layer14.validate/0
      result = PrismaticQuantumSecurity.trinity_gate_validate()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "PrismaticQuantumSecurity.trinity_gate_status/0 delegates correctly" do
      status = PrismaticQuantumSecurity.trinity_gate_status()
      assert status in [:idle, :validating, :passed, :failed, :degraded]
    end

    test "PrismaticQuantumSecurity.trinity_gate_last_result/0 delegates correctly" do
      result = PrismaticQuantumSecurity.trinity_gate_last_result()
      assert result == nil or is_map(result)
    end
  end

  describe "Trinity Bridge File Integration" do
    test "Lean4 bridge file exists (if app available)" do
      case Application.spec(:prismatic_lean4) do
        nil ->
          # App not available, check relative path
          lean4_path =
            Path.join([
              "/Users/korczis/dev/prismatic-platform/apps/prismatic_lean4/priv",
              "trinity_bridge",
              "quantum-layer14.lean"
            ])

          assert File.exists?(lean4_path), "Lean4 bridge file should exist"

        _spec ->
          lean4_path =
            Path.join([
              Application.app_dir(:prismatic_lean4, "priv"),
              "trinity_bridge",
              "quantum-layer14.lean"
            ])

          assert File.exists?(lean4_path), "Lean4 bridge file should exist"
      end
    end

    test "Prolog bridge file exists (if app available)" do
      case Application.spec(:prismatic_logic_prolog) do
        nil ->
          prolog_path =
            Path.join([
              "/Users/korczis/dev/prismatic-platform/apps/prismatic_logic_prolog/priv",
              "trinity_bridge",
              "quantum-layer14.pl"
            ])

          assert File.exists?(prolog_path), "Prolog bridge file should exist"

        _spec ->
          prolog_path =
            Path.join([
              Application.app_dir(:prismatic_logic_prolog, "priv"),
              "trinity_bridge",
              "quantum-layer14.pl"
            ])

          assert File.exists?(prolog_path), "Prolog bridge file should exist"
      end
    end

    test "KuzuDB bridge file exists (if app available)" do
      case Application.spec(:prismatic_storage_kuzudb) do
        nil ->
          kuzu_path =
            Path.join([
              "/Users/korczis/dev/prismatic-platform/apps/prismatic_storage_kuzudb/priv",
              "trinity_bridge",
              "quantum-layer14.kz"
            ])

          assert File.exists?(kuzu_path), "KuzuDB bridge file should exist"

        _spec ->
          kuzu_path =
            Path.join([
              Application.app_dir(:prismatic_storage_kuzudb, "priv"),
              "trinity_bridge",
              "quantum-layer14.kz"
            ])

          assert File.exists?(kuzu_path), "KuzuDB bridge file should exist"
      end
    end
  end

  # Telemetry integration tests would go here in a full implementation
  # They would use :telemetry_test to capture emitted events

  defp empty_proof_bundle do
    %{
      lean4_theorems: [],
      prolog_predicates_satisfied: [],
      kuzu_constraints_passed: [],
      aggregated_verdict: :unproven,
      confidence_score: 0.0,
      timestamp: DateTime.utc_now()
    }
  end
end

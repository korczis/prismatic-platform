defmodule PrismaticPlatform.Integration.QuantumSecurityTest do
  @moduledoc """
  Comprehensive integration tests for Generation 21+ Quantum Security System.

  Tests cover:
  - Post-quantum cryptographic algorithms (Kyber, Dilithium, FALCON, SPHINCS+)
  - Quantum threat monitoring and detection
  - Trinity Gate Layer 14 validation
  - Security level management (128-bit, 192-bit, 256-bit)
  - Autonomous crypto evolution capabilities
  - Performance validation for cryptographic operations
  - Integration with main platform security infrastructure
  """

  use ExUnit.Case, async: false

  alias PrismaticQuantumSecurity
  alias PrismaticQuantumSecurity.Foundation
  alias PrismaticQuantumSecurity.PostQuantumCrypto

  @moduletag :integration
  @moduletag :quantum_security
  @moduletag timeout: 60_000

  describe "Quantum Security System Integration" do
    setup do
      # Ensure quantum security environment is active
      System.put_env("PRISMATIC_QUANTUM_MODE", "active")
      System.put_env("QUANTUM_ENABLED", "true")
      System.put_env("QUANTUM_SECURITY_LEVEL", "high")

      # Allow time for environment activation
      :timer.sleep(100)

      on_exit(fn ->
        System.delete_env("PRISMATIC_QUANTUM_MODE")
        System.delete_env("QUANTUM_ENABLED")
        System.delete_env("QUANTUM_SECURITY_LEVEL")
      end)

      :ok
    end

    test "quantum security system loads successfully" do
      # Verify quantum security module loads without errors
      assert {:module, PrismaticQuantumSecurity} = Code.ensure_loaded(PrismaticQuantumSecurity)
      assert {:module, PrismaticQuantumSecurity.Foundation} = Code.ensure_loaded(PrismaticQuantumSecurity.Foundation)
    end

    test "quantum security self-test executes successfully" do
      # Execute comprehensive self-test for quantum security components
      assert {:ok, test_results} = PrismaticQuantumSecurity.self_test()

      assert test_results.status == :passed
      assert test_results.algorithms_tested >= 4  # Kyber, Dilithium, FALCON, SPHINCS+
      assert test_results.security_levels_validated >= 3  # 128, 192, 256-bit
      assert test_results.nist_compliance == true
      assert is_list(test_results.performance_benchmarks)
    end

    test "post-quantum cryptographic algorithms validation" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test each NIST post-quantum algorithm
      algorithms = [:kyber, :dilithium, :falcon, :sphincs_plus]

      for algorithm <- algorithms do
        assert {:ok, result} = PrismaticQuantumSecurity.test_algorithm(algorithm)

        assert result.algorithm == algorithm
        assert result.nist_compliant == true
        assert is_number(result.performance_ms)
        assert result.performance_ms < 1000  # Should complete within 1 second

        # Validate security levels for each algorithm
        assert length(result.security_levels) >= 3
        assert :level_128 in result.security_levels
        assert :level_256 in result.security_levels
      end
    end

    test "security level management functionality" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test security level configuration
      security_levels = [128, 192, 256]

      for level <- security_levels do
        assert {:ok, config} = PrismaticQuantumSecurity.configure_security_level(level)

        assert config.security_level == level
        assert is_list(config.enabled_algorithms)
        assert config.quantum_resistant == true
        assert is_number(config.estimated_performance_impact)
      end
    end

    test "quantum threat monitoring capabilities" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test threat monitoring system
      assert {:ok, monitor_status} = PrismaticQuantumSecurity.start_threat_monitoring()

      assert monitor_status.monitoring_active == true
      assert is_map(monitor_status.threat_indicators)
      assert is_list(monitor_status.security_events)

      # Test threat detection
      # Simulate a quantum threat scenario
      assert {:ok, detection_result} = PrismaticQuantumSecurity.detect_quantum_threats(%{
        quantum_computer_probability: 0.85,
        shor_algorithm_detected: false,
        grover_algorithm_detected: false
      })

      assert is_boolean(detection_result.threat_detected)
      assert is_number(detection_result.threat_level)
      assert detection_result.threat_level >= 0.0 and detection_result.threat_level <= 1.0
    end

    test "trinity gate layer 14 validation" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test Trinity Gate Layer 14 quantum validation
      test_data = %{
        cryptographic_primitive: :key_exchange,
        algorithm: :kyber,
        security_level: 256,
        payload: "test_quantum_validation_payload"
      }

      assert {:ok, validation_result} = PrismaticQuantumSecurity.trinity_gate_validate(test_data)

      assert validation_result.layer == 14
      assert validation_result.quantum_validated == true
      assert validation_result.resistance_level >= :quantum_safe
      assert is_map(validation_result.validation_metadata)
      assert validation_result.validation_time_ms < 100  # Should be fast
    end

    test "autonomous crypto evolution capabilities" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test autonomous algorithm adaptation
      evolution_context = %{
        threat_landscape: :advancing,
        performance_requirements: :high,
        security_requirements: :maximum
      }

      assert {:ok, evolution_result} = PrismaticQuantumSecurity.evolve_cryptography(evolution_context)

      assert is_list(evolution_result.recommended_algorithms)
      assert is_map(evolution_result.performance_projections)
      assert is_map(evolution_result.security_analysis)
      assert evolution_result.evolution_confidence >= 0.8

      # Should recommend quantum-safe algorithms
      recommended_names = Enum.map(evolution_result.recommended_algorithms, & &1.name)
      quantum_safe_algorithms = [:kyber, :dilithium, :falcon, :sphincs_plus]

      assert Enum.any?(recommended_names, fn name -> name in quantum_safe_algorithms end)
    end

    test "cryptographic performance benchmarks" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Benchmark all post-quantum algorithms
      algorithms = [:kyber, :dilithium, :falcon, :sphincs_plus]

      for algorithm <- algorithms do
        assert {:ok, benchmark} = PrismaticQuantumSecurity.benchmark_algorithm(algorithm)

        assert benchmark.algorithm == algorithm
        assert is_number(benchmark.key_generation_ms)
        assert is_number(benchmark.encryption_ms)
        assert is_number(benchmark.decryption_ms)
        assert is_number(benchmark.throughput_ops_per_sec)

        # Performance requirements for production readiness
        assert benchmark.key_generation_ms < 10_000  # <10s for key generation
        assert benchmark.encryption_ms < 1_000       # <1s for encryption
        assert benchmark.decryption_ms < 1_000       # <1s for decryption
        assert benchmark.throughput_ops_per_sec > 10 # >10 ops/sec minimum
      end
    end

    test "integration with platform telemetry" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Verify quantum security telemetry integration
      telemetry_events = []
      test_pid = self()

      # Attach telemetry handler
      :telemetry.attach(
        "quantum_security_test",
        [:quantum_security, :operation, :complete],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      # Trigger quantum security operation that should emit telemetry
      {:ok, _} = PrismaticQuantumSecurity.test_algorithm(:kyber)

      # Wait for telemetry event
      receive do
        {:telemetry_event, event, measurements, metadata} ->
          assert event == [:quantum_security, :operation, :complete]
          assert is_map(measurements)
          assert is_map(metadata)
          assert metadata.algorithm == :kyber
      after
        1000 -> flunk("Expected telemetry event not received")
      end

      # Cleanup
      :telemetry.detach("quantum_security_test")
    end

    test "quantum security database schema integration" do
      # Verify quantum-related database tables exist and are accessible
      # Note: This test assumes quantum tables are created via migrations

      # Test quantum security events table
      query_result = Ecto.Adapters.SQL.query!(
        Prismatic.Repo,
        "SELECT count(*) FROM quantum_security_events",
        []
      )

      assert {:ok, %{rows: [[count]]}} = {:ok, query_result}
      assert is_integer(count)

      # Test quantum algorithms table
      query_result = Ecto.Adapters.SQL.query!(
        Prismatic.Repo,
        "SELECT count(*) FROM quantum_algorithms",
        []
      )

      assert {:ok, %{rows: [[count]]}} = {:ok, query_result}
      assert is_integer(count)
    end
  end

  describe "Performance and Scalability" do
    test "concurrent quantum cryptographic operations" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test concurrent algorithm execution
      tasks = for i <- 1..5 do
        Task.async(fn ->
          algorithm = Enum.at([:kyber, :dilithium, :falcon, :sphincs_plus], rem(i, 4))
          PrismaticQuantumSecurity.test_algorithm(algorithm)
        end)
      end

      results = Task.await_many(tasks, 30_000)

      # All concurrent operations should succeed
      assert Enum.all?(results, fn result ->
        match?({:ok, _}, result)
      end)
    end

    test "memory usage during intensive quantum operations" do
      initial_memory = :erlang.memory(:total)

      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Perform intensive quantum operations
      for _i <- 1..10 do
        {:ok, _} = PrismaticQuantumSecurity.test_algorithm(:kyber)
        {:ok, _} = PrismaticQuantumSecurity.benchmark_algorithm(:dilithium)
      end

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable
      max_expected_increase = 200 * 1024 * 1024  # 200MB
      assert memory_increase < max_expected_increase,
        "Memory usage increased by #{memory_increase} bytes, exceeds #{max_expected_increase}"
    end

    test "quantum security response time under load" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test response time consistency under load
      response_times = for _i <- 1..20 do
        start_time = :erlang.monotonic_time(:microsecond)
        {:ok, _} = PrismaticQuantumSecurity.trinity_gate_validate(%{
          algorithm: :kyber,
          security_level: 256,
          payload: "load_test_payload"
        })
        :erlang.monotonic_time(:microsecond) - start_time
      end

      # Calculate statistics
      avg_time = Enum.sum(response_times) / length(response_times)
      max_time = Enum.max(response_times)

      # Performance requirements
      assert avg_time < 100_000, "Average response time #{avg_time}μs exceeds 100ms"
      assert max_time < 500_000, "Maximum response time #{max_time}μs exceeds 500ms"
    end
  end

  describe "Error Handling and Recovery" do
    test "handles invalid algorithm parameters gracefully" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test with invalid algorithm
      assert {:error, reason} = PrismaticQuantumSecurity.test_algorithm(:invalid_algorithm)
      assert is_binary(reason) or is_atom(reason)

      # Test with invalid security level
      assert {:error, reason} = PrismaticQuantumSecurity.configure_security_level(999)
      assert is_binary(reason) or is_atom(reason)
    end

    test "recovers from cryptographic failures" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Simulate cryptographic operation failure scenario
      test_data = %{
        algorithm: :kyber,
        security_level: 256,
        payload: "",  # Empty payload to potentially trigger error
        force_error: true
      }

      result = PrismaticQuantumSecurity.trinity_gate_validate(test_data)

      # Should handle error gracefully
      case result do
        {:ok, validation_result} ->
          assert is_map(validation_result)
        {:error, reason} ->
          assert is_binary(reason) or is_atom(reason)
      end
    end

    test "maintains security during system stress" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Stress test with multiple concurrent security operations
      stress_tasks = for i <- 1..20 do
        Task.async(fn ->
          case rem(i, 3) do
            0 ->
              PrismaticQuantumSecurity.test_algorithm(:kyber)
            1 ->
              PrismaticQuantumSecurity.configure_security_level(256)
            2 ->
              PrismaticQuantumSecurity.trinity_gate_validate(%{
                algorithm: :dilithium,
                security_level: 192,
                payload: "stress_test_#{i}"
              })
          end
        end)
      end

      results = Task.await_many(stress_tasks, 60_000)

      # At least 80% of operations should succeed during stress
      success_count = Enum.count(results, fn result ->
        match?({:ok, _}, result)
      end)

      success_rate = success_count / length(results)
      assert success_rate >= 0.8, "Success rate #{success_rate} below 80% threshold"
    end
  end

  describe "Security Compliance and Validation" do
    test "validates NIST compliance for all algorithms" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      nist_algorithms = [:kyber, :dilithium, :falcon, :sphincs_plus]

      for algorithm <- nist_algorithms do
        assert {:ok, compliance_result} = PrismaticQuantumSecurity.validate_nist_compliance(algorithm)

        assert compliance_result.algorithm == algorithm
        assert compliance_result.nist_standardized == true
        assert compliance_result.compliance_level in [:full, :provisional, :candidate]
        assert is_list(compliance_result.security_levels)
        assert compliance_result.quantum_resistant == true
      end
    end

    test "validates security level guarantees" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      security_levels = [128, 192, 256]

      for level <- security_levels do
        assert {:ok, guarantee} = PrismaticQuantumSecurity.validate_security_guarantees(level)

        assert guarantee.security_level == level
        assert guarantee.quantum_attack_resistance >= level
        assert guarantee.classical_attack_resistance >= level
        assert is_list(guarantee.supported_algorithms)
        assert guarantee.security_margin > 1.0  # Safety margin
      end
    end

    test "validates threat detection accuracy" do
      {:ok, _} = PrismaticQuantumSecurity.self_test()

      # Test with known quantum threat indicators
      high_threat_scenario = %{
        quantum_computer_probability: 0.95,
        shor_algorithm_detected: true,
        grover_algorithm_detected: true,
        quantum_annealing_detected: false
      }

      assert {:ok, detection} = PrismaticQuantumSecurity.detect_quantum_threats(high_threat_scenario)
      assert detection.threat_detected == true
      assert detection.threat_level > 0.8

      # Test with low threat scenario
      low_threat_scenario = %{
        quantum_computer_probability: 0.1,
        shor_algorithm_detected: false,
        grover_algorithm_detected: false,
        quantum_annealing_detected: false
      }

      assert {:ok, detection} = PrismaticQuantumSecurity.detect_quantum_threats(low_threat_scenario)
      assert detection.threat_detected == false
      assert detection.threat_level < 0.3
    end
  end
end

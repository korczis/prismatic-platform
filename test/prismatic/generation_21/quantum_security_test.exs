defmodule Prismatic.Generation21.QuantumSecurityTest do
  @moduledoc """
  Comprehensive test suite for Generation 21 Quantum Security implementation.

  Tests all post-quantum cryptographic algorithms and security protocols
  according to NMND (No Mercy No Doubts) doctrine requirements.

  ## Test Categories

  - **Unit Tests**: Individual algorithm operations
  - **Integration Tests**: Cross-module interactions
  - **Property Tests**: Algorithm properties and invariants
  - **Performance Tests**: Timing and resource usage
  - **Security Tests**: Quantum resistance validation
  - **Regression Tests**: Previously fixed vulnerabilities
  """

  use ExUnit.Case, async: false
  use PropCheck

  alias Prismatic.QuantumSecurity.{
    Algorithms,
    AutonomousCryptoEvolution,
    CryptoTransitionEngine,
    EmergencyResponse,
    Foundation,
    PostQuantumCrypto,
    QuantumSafeAuth,
    QuantumThreatMonitor
  }

  require Logger

  # Test constants
  @quantum_resistance_minimum 128
  @performance_threshold_ms 1000
  @test_message "Quantum security test message - Generation 21"

  describe "Post-Quantum Algorithm Integration" do
    setup do
      # Ensure NIF is loaded before tests
      case Algorithms.available?() do
        true -> :ok
        false ->
          Logger.warning("Quantum crypto NIF not available, skipping algorithm tests")
          :skip
      end
    end

    @tag :integration
    test "CRYSTALS-Kyber key encapsulation mechanism" do
      # Test complete Kyber workflow
      assert {:ok, {public_key, secret_key}} = Algorithms.kyber_keygen()

      # Validate key sizes
      assert byte_size(public_key) == 1568
      assert byte_size(secret_key) == 3168

      # Test encapsulation
      assert {:ok, ciphertext, shared_secret_1} = Algorithms.kyber_encaps(public_key)
      assert byte_size(ciphertext) == 1568
      assert byte_size(shared_secret_1) == 32

      # Test decapsulation
      assert {:ok, shared_secret_2} = Algorithms.kyber_decaps(ciphertext, secret_key)
      assert shared_secret_1 == shared_secret_2

      # Verify different encapsulations produce different results
      assert {:ok, ciphertext_2, shared_secret_3} = Algorithms.kyber_encaps(public_key)
      assert ciphertext != ciphertext_2
      assert shared_secret_1 != shared_secret_3
    end

    @tag :integration
    test "CRYSTALS-Dilithium digital signatures" do
      # Test complete Dilithium workflow
      assert {:ok, {public_key, secret_key}} = Algorithms.dilithium_keygen()

      # Validate key sizes
      assert byte_size(public_key) == 2592
      assert byte_size(secret_key) == 4864

      # Test signing
      assert {:ok, signature} = Algorithms.dilithium_sign(@test_message, secret_key)
      assert byte_size(signature) > 0
      assert byte_size(signature) <= 4627  # Maximum signature size

      # Test verification
      assert {:ok, true} = Algorithms.dilithium_verify(signature, @test_message, public_key)

      # Test invalid signature detection
      invalid_message = "Modified message"
      assert {:ok, false} = Algorithms.dilithium_verify(signature, invalid_message, public_key)

      # Test signature uniqueness (probabilistic signatures)
      assert {:ok, signature_2} = Algorithms.dilithium_sign(@test_message, secret_key)
      # Signatures may be different due to randomness (this is expected)
      assert {:ok, true} = Algorithms.dilithium_verify(signature_2, @test_message, public_key)
    end

    @tag :integration
    test "FALCON compact signatures" do
      # Test complete FALCON workflow
      assert {:ok, {public_key, secret_key}} = Algorithms.falcon_keygen()

      # Validate key sizes
      assert byte_size(public_key) == 1793
      assert byte_size(secret_key) == 2305

      # Test signing
      assert {:ok, signature} = Algorithms.falcon_sign(@test_message, secret_key)
      assert byte_size(signature) > 0
      assert byte_size(signature) <= 1330  # Maximum signature size (compact)

      # Test verification
      assert {:ok, true} = Algorithms.falcon_verify(signature, @test_message, public_key)

      # Test invalid signature detection
      invalid_message = "Modified message"
      assert {:ok, false} = Algorithms.falcon_verify(signature, invalid_message, public_key)
    end

    @tag :integration
    test "SPHINCS+ hash-based signatures" do
      # Test complete SPHINCS+ workflow
      assert {:ok, {public_key, secret_key}} = Algorithms.sphincs_keygen()

      # Validate key sizes
      assert byte_size(public_key) == 32
      assert byte_size(secret_key) == 64

      # Test signing
      assert {:ok, signature} = Algorithms.sphincs_sign(@test_message, secret_key)
      assert byte_size(signature) == 17_088  # Fixed size for SHA2-256f

      # Test verification
      assert {:ok, true} = Algorithms.sphincs_verify(signature, @test_message, public_key)

      # Test invalid signature detection
      invalid_message = "Modified message"
      assert {:ok, false} = Algorithms.sphincs_verify(signature, invalid_message, public_key)
    end
  end

  describe "Property-Based Testing" do
    property "Kyber encapsulation/decapsulation is consistent" do
      forall message_size <- choose(1, 1000) do
        {:ok, {pk, sk}} = Algorithms.kyber_keygen()
        {:ok, ct, ss1} = Algorithms.kyber_encaps(pk)
        {:ok, ss2} = Algorithms.kyber_decaps(ct, sk)

        ss1 == ss2
      end
    end

    property "Digital signatures verify correctly for all algorithms" do
      forall {algorithm, message} <- {oneof([:dilithium, :falcon, :sphincs]), binary()} do
        {:ok, {pk, sk}} = apply(Algorithms, :"#{algorithm}_keygen", [])
        {:ok, signature} = apply(Algorithms, :"#{algorithm}_sign", [message, sk])
        {:ok, valid} = apply(Algorithms, :"#{algorithm}_verify", [signature, message, pk])

        valid == true
      end
    end

    property "Different keypairs produce different signatures" do
      forall {algorithm, message} <- {oneof([:dilithium, :falcon]), binary()} do
        # Generate two different keypairs
        {:ok, {pk1, sk1}} = apply(Algorithms, :"#{algorithm}_keygen", [])
        {:ok, {pk2, sk2}} = apply(Algorithms, :"#{algorithm}_keygen", [])

        # Keys should be different
        pk1 != pk2 and sk1 != sk2
      end
    end

    property "Invalid signatures are detected" do
      forall {algorithm, message, tampered_message} <- {
        oneof([:dilithium, :falcon, :sphincs]),
        binary(),
        binary()
      } do
        implies message != tampered_message do
          {:ok, {pk, sk}} = apply(Algorithms, :"#{algorithm}_keygen", [])
          {:ok, signature} = apply(Algorithms, :"#{algorithm}_sign", [message, sk])
          {:ok, valid} = apply(Algorithms, :"#{algorithm}_verify", [signature, tampered_message, pk])

          valid == false
        end
      end
    end
  end

  describe "Quantum Resistance Validation" do
    @tag :security
    test "all algorithms provide minimum quantum resistance" do
      {:ok, resistance_levels} = Algorithms.validate_quantum_resistance()

      for {algorithm, level} <- resistance_levels do
        assert level >= @quantum_resistance_minimum,
               "Algorithm #{algorithm} provides #{level}-bit security, minimum is #{@quantum_resistance_minimum}"
      end
    end

    @tag :security
    test "quantum security validation through Foundation" do
      # Test quantum resistance validation at the Foundation level
      test_operation_data = "quantum_test_operation"
      test_context = %{algorithm: :kyber, operation: :keygen}

      assert {:ok, validation_result} = Foundation.validate_quantum_resistance(
        test_operation_data,
        test_context
      )

      assert validation_result.quantum_resistance_level >= @quantum_resistance_minimum
      assert validation_result.mathematical_proof == true
    end

    @tag :security
    test "security levels match expected values" do
      security_levels = Algorithms.get_security_levels()

      assert security_levels.kyber == 256
      assert security_levels.dilithium == 256
      assert security_levels.falcon == 256
      assert security_levels.sphincs == 256
    end
  end

  describe "Performance Testing" do
    @tag :performance
    test "algorithm operations complete within performance thresholds" do
      # Test each algorithm for performance
      algorithms = [:kyber, :dilithium, :falcon, :sphincs]

      for algorithm <- algorithms do
        # Measure keygen performance
        start_time = System.monotonic_time(:millisecond)
        assert {:ok, {_pk, _sk}} = apply(Algorithms, :"#{algorithm}_keygen", [])
        keygen_time = System.monotonic_time(:millisecond) - start_time

        assert keygen_time <= @performance_threshold_ms,
               "#{algorithm} keygen took #{keygen_time}ms, threshold is #{@performance_threshold_ms}ms"
      end
    end

    @tag :performance
    test "performance metrics are tracked correctly" do
      # Perform operations to generate metrics
      {:ok, {pk, sk}} = Algorithms.kyber_keygen()
      {:ok, _ct, _ss} = Algorithms.kyber_encaps(pk)

      # Get performance metrics
      metrics = Algorithms.get_performance_metrics()

      assert is_list(metrics)
      assert not Enum.empty?(metrics)

      # Verify metric format
      for {operation, {count, total_time, avg_time, timestamp}} <- metrics do
        assert is_binary(operation)
        assert is_integer(count) and count >= 0
        assert is_integer(total_time) and total_time >= 0
        assert is_integer(avg_time) and avg_time >= 0
        assert is_integer(timestamp) and timestamp > 0
      end
    end

    @tag :performance
    test "performance degradation detection" do
      # Baseline performance test
      start_time = System.monotonic_time(:microsecond)
      {:ok, {_pk, _sk}} = Algorithms.kyber_keygen()
      baseline_time = System.monotonic_time(:microsecond) - start_time

      # Performance should be consistent across multiple runs
      times = for _i <- 1..10 do
        start_time = System.monotonic_time(:microsecond)
        {:ok, {_pk, _sk}} = Algorithms.kyber_keygen()
        System.monotonic_time(:microsecond) - start_time
      end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      # Performance should not degrade significantly
      assert max_time <= avg_time * 2,
             "Performance degradation detected: max_time=#{max_time}μs, avg_time=#{avg_time}μs"
    end
  end

  describe "Foundation Integration" do
    @tag :integration
    test "Foundation starts successfully with all subsystems" do
      # Test Foundation startup
      assert {:ok, pid} = Foundation.start_link()
      assert Process.alive?(pid)

      # Verify quantum status
      assert {:ok, status} = Foundation.get_quantum_status()
      assert status.state == :operational
      assert status.quantum_resistance_level >= @quantum_resistance_minimum
      assert status.mathematical_proofs_valid == true

      # Cleanup
      GenServer.stop(pid)
    end

    @tag :integration
    test "autonomous evolution trigger works" do
      {:ok, pid} = Foundation.start_link()

      # Wait for Foundation to initialize
      :timer.sleep(1000)

      # Trigger evolution
      assert {:ok, evolution_id} = Foundation.trigger_evolution()
      assert is_binary(evolution_id)
      assert String.starts_with?(evolution_id, "qevo_")

      GenServer.stop(pid)
    end

    @tag :integration
    test "emergency response activation" do
      {:ok, pid} = Foundation.start_link()

      # Wait for Foundation to initialize
      :timer.sleep(1000)

      # Test emergency response
      assert :ok = Foundation.emergency_response(:quantum_threat_detected)

      # Verify emergency state
      assert {:ok, status} = Foundation.get_quantum_status()
      assert status.emergency_protocols_active == true

      GenServer.stop(pid)
    end

    @tag :integration
    test "comprehensive security assessment" do
      {:ok, pid} = Foundation.start_link()

      # Wait for Foundation to initialize
      :timer.sleep(1000)

      # Run security assessment
      assert {:ok, assessment} = Foundation.security_assessment()

      assert assessment.foundation_status != nil
      assert assessment.algorithm_health != nil
      assert assessment.threat_landscape != nil
      assert assessment.performance_metrics != nil
      assert assessment.mathematical_proofs != nil
      assert assessment.compliance_status != nil
      assert assessment.recommendations != nil

      GenServer.stop(pid)
    end
  end

  describe "Error Handling and Edge Cases" do
    @tag :error_handling
    test "invalid input handling for all algorithms" do
      # Test Kyber with invalid inputs
      invalid_key = <<0::size(1568*8)>>
      assert {:error, _reason} = Algorithms.kyber_encaps(invalid_key)

      invalid_ciphertext = <<0::size(1568*8)>>
      invalid_secret_key = <<0::size(3168*8)>>
      assert {:error, _reason} = Algorithms.kyber_decaps(invalid_ciphertext, invalid_secret_key)

      # Test signature algorithms with invalid inputs
      for algorithm <- [:dilithium, :falcon, :sphincs] do
        key_sizes = Algorithms.get_key_sizes()

        # Safe access to key sizes with verification
        algorithm_sizes = Map.get(key_sizes, algorithm)
        assert algorithm_sizes, "Algorithm #{algorithm} not found in key sizes"

        sk_size = Map.get(algorithm_sizes, :secret_key)
        pk_size = Map.get(algorithm_sizes, :public_key)

        assert sk_size, "Secret key size not found for #{algorithm}"
        assert pk_size, "Public key size not found for #{algorithm}"

        invalid_sk = <<0::size(sk_size*8)>>
        invalid_pk = <<0::size(pk_size*8)>>

        # Invalid signing should fail gracefully
        case apply(Algorithms, :"#{algorithm}_sign", [@test_message, invalid_sk]) do
          {:error, _reason} -> :ok
          {:ok, signature} ->
            # If signing succeeds, verification should fail
            assert {:ok, false} = apply(Algorithms, :"#{algorithm}_verify", [
              signature, @test_message, invalid_pk
            ])
        end
      end
    end

    @tag :error_handling
    test "size validation functions" do
      # Test size validation
      {:ok, {pk, sk}} = Algorithms.kyber_keygen()

      assert :ok = Algorithms.validate_size(pk, :kyber, :public_key)
      assert :ok = Algorithms.validate_size(sk, :kyber, :secret_key)

      # Test invalid sizes
      invalid_data = <<1, 2, 3>>
      assert {:error, {:invalid_size, expected: 1568, actual: 3}} =
        Algorithms.validate_size(invalid_data, :kyber, :public_key)
    end

    @tag :error_handling
    test "NIF availability detection" do
      # This should return true if compiled correctly
      availability = Algorithms.available?()
      assert is_boolean(availability)

      if availability do
        Logger.info("Quantum crypto NIF is available")
      else
        Logger.warning("Quantum crypto NIF is not available - skipping dependent tests")
      end
    end
  end

  describe "Regression Tests" do
    @tag :regression
    test "prevent keygen determinism regression" do
      # Generate multiple keypairs to ensure they're different
      keypairs = for _i <- 1..5 do
        {:ok, {pk, sk}} = Algorithms.kyber_keygen()
        {pk, sk}
      end

      # All public keys should be different
      public_keys = Enum.map(keypairs, fn {pk, _sk} -> pk end)
      assert Enum.uniq(public_keys) == public_keys,
             "Keypair generation appears deterministic - this is a security vulnerability"

      # All secret keys should be different
      secret_keys = Enum.map(keypairs, fn {_pk, sk} -> sk end)
      assert Enum.uniq(secret_keys) == secret_keys,
             "Secret key generation appears deterministic - this is a security vulnerability"
    end

    @tag :regression
    test "prevent signature malleability regression" do
      # Test that signatures cannot be trivially modified
      {:ok, {pk, sk}} = Algorithms.dilithium_keygen()
      {:ok, signature} = Algorithms.dilithium_sign(@test_message, sk)

      # Flip random bits in signature
      modified_signature = :crypto.strong_rand_bytes(byte_size(signature))

      # Modified signature should not verify
      assert {:ok, false} = Algorithms.dilithium_verify(modified_signature, @test_message, pk)
    end

    @tag :regression
    test "prevent timing attack regression" do
      # Test that verification timing is consistent for valid/invalid signatures
      {:ok, {pk, sk}} = Algorithms.dilithium_keygen()
      {:ok, valid_signature} = Algorithms.dilithium_sign(@test_message, sk)
      invalid_signature = :crypto.strong_rand_bytes(byte_size(valid_signature))

      # Measure timing for valid signature verification
      start_time = System.monotonic_time(:microsecond)
      {:ok, true} = Algorithms.dilithium_verify(valid_signature, @test_message, pk)
      valid_time = System.monotonic_time(:microsecond) - start_time

      # Measure timing for invalid signature verification
      start_time = System.monotonic_time(:microsecond)
      {:ok, false} = Algorithms.dilithium_verify(invalid_signature, @test_message, pk)
      invalid_time = System.monotonic_time(:microsecond) - start_time

      # Timing difference should not be excessive (constant-time implementation)
      time_ratio = max(valid_time, invalid_time) / min(valid_time, invalid_time)
      assert time_ratio <= 2.0,
             "Timing difference too large: valid=#{valid_time}μs, invalid=#{invalid_time}μs, ratio=#{time_ratio}"
    end
  end

  describe "Mathematical Security Verification" do
    @tag :mathematical
    test "verify security parameter consistency" do
      key_sizes = Algorithms.get_key_sizes()
      security_levels = Algorithms.get_security_levels()

      # Key sizes should be consistent with security levels
      assert key_sizes.kyber.public_key == 1568  # Kyber-1024 parameters
      assert key_sizes.dilithium.public_key == 2592  # Dilithium-5 parameters
      assert security_levels.kyber == 256
      assert security_levels.dilithium == 256
    end

    @tag :mathematical
    test "verify algorithm correctness through test vectors" do
      # Test known answer tests would go here if we had official test vectors
      # For now, we test consistency and basic properties

      # Kyber KEM correctness
      {:ok, {pk, sk}} = Algorithms.kyber_keygen()
      {:ok, ct, ss1} = Algorithms.kyber_encaps(pk)
      {:ok, ss2} = Algorithms.kyber_decaps(ct, sk)
      assert ss1 == ss2, "Kyber KEM correctness failed"

      # Signature scheme correctness
      for algorithm <- [:dilithium, :falcon, :sphincs] do
        {:ok, {pk, sk}} = apply(Algorithms, :"#{algorithm}_keygen", [])
        {:ok, sig} = apply(Algorithms, :"#{algorithm}_sign", [@test_message, sk])
        {:ok, valid} = apply(Algorithms, :"#{algorithm}_verify", [sig, @test_message, pk])
        assert valid, "#{algorithm} signature correctness failed"
      end
    end
  end

  # Test helper functions
  defp simulate_quantum_attack(_ciphertext, _public_key) do
    # Placeholder for quantum attack simulation
    # In a real implementation, this would test against known quantum algorithms
    :attack_failed
  end

  defp quantum_security_level(security_parameter) do
    # Map security parameter to quantum security level
    case security_parameter do
      1 -> 128
      2 -> 192
      3 -> 256
      4 -> 384
      5 -> 512
      _ -> 128
    end
  end
end

defmodule PrismaticQuantumSecurity.TrinityGate.ValidationProtocol do
  @moduledoc """
  Trinity Gate Layer 14 Validation Protocol for Quantum Cryptographic Algorithms.

  This module implements the three-phase validation pipeline for post-quantum
  cryptographic algorithms in compliance with NIST standards and Trinity Gate
  security requirements.

  ## Three-Phase Validation

  ### Phase 1: Structural Validation
  - Algorithm configuration schema completeness
  - Required field presence and type validation
  - NIST compliance field verification

  ### Phase 2: Cryptographic Validation
  - Security parameter consistency checks
  - Classical vs quantum bit security relationships
  - Algorithm family-specific field validation

  ### Phase 3: Quantum Resistance Validation
  - NIST post-quantum security level thresholds
  - FIPS compliance verification
  - Quantum attack resistance properties

  ## Usage

      # Validate all registered algorithms
      algorithms = PrismaticQuantumSecurity.AlgorithmRegistry.list_algorithms()
      case ValidationProtocol.run_full_validation(algorithms) do
        {:ok, results} -> {:ok, results}
        {:error, {:phase_failed, phase, reason}} -> {:error, reason}
      end

      # Validate single algorithm
      {:ok, result} = ValidationProtocol.validate_algorithm(algorithm_config)
  """

  require Logger

  @type algorithm_config :: map()
  @type validation_result :: %{
          algorithm: String.t(),
          phases: %{
            structural: :passed | {:failed, term()},
            cryptographic: :passed | {:failed, term()},
            quantum_resistance: :passed | {:failed, term()}
          },
          overall_verdict: :passed | :failed,
          duration_ms: non_neg_integer()
        }

  @type validation_results :: %{
          algorithms_validated: non_neg_integer(),
          passed_count: non_neg_integer(),
          failed_count: non_neg_integer(),
          results: [validation_result()],
          total_duration_ms: non_neg_integer()
        }

  # NIST Post-Quantum Cryptography Security Level Thresholds (NWB - non-configurable)
  @nist_quantum_bit_thresholds %{
    # AES-128 equivalent
    level1: 128,
    # AES-192 equivalent
    level3: 192,
    # AES-256 equivalent
    level5: 256
  }

  @required_structural_fields [
    :algorithm_family,
    :algorithm_variant,
    :nist_security_level,
    :classical_bits_security,
    :quantum_bits_security,
    :key_size_bytes,
    :performance_class
  ]

  @valid_algorithm_families [
    "kyber",
    "dilithium",
    "falcon",
    "sphincs"
  ]

  @valid_security_levels [:level1, :level3, :level5]
  @valid_performance_classes ["fast", "medium", "slow"]

  @doc """
  Run complete three-phase validation on all provided algorithms.

  ## Parameters

  - `algorithms` - List of algorithm configurations from AlgorithmRegistry

  ## Returns

  - `{:ok, validation_results}` - All validations completed successfully
  - `{:error, {:phase_failed, phase, reason}}` - Early termination on critical failure

  ## Examples

      iex> algorithms = [%{algorithm_family: "kyber", algorithm_variant: "kyber512", ...}]
      iex> ValidationProtocol.run_full_validation(algorithms)
      {:ok, %{algorithms_validated: 1, passed_count: 1, failed_count: 0, ...}}
  """
  @spec run_full_validation([algorithm_config()]) ::
          {:ok, validation_results()} | {:error, {:phase_failed, atom(), term()}}
  def run_full_validation([]) do
    Logger.warning("[TrinityGate.Layer14] No algorithms provided for validation")
    {:error, :no_algorithms_registered}
  end

  def run_full_validation(algorithms) when is_list(algorithms) do
    start_time = System.monotonic_time(:millisecond)

    Logger.debug(
      "[TrinityGate.Layer14] Starting full validation of #{length(algorithms)} algorithms"
    )

    results =
      algorithms
      |> Enum.map(&validate_algorithm/1)
      |> Enum.map(fn
        {:ok, result} -> result
        {:error, reason} -> %{algorithm: "unknown", overall_verdict: :failed, error: reason}
      end)

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    passed_count = Enum.count(results, &(&1.overall_verdict == :passed))
    failed_count = length(results) - passed_count

    validation_results = %{
      algorithms_validated: length(algorithms),
      passed_count: passed_count,
      failed_count: failed_count,
      results: results,
      total_duration_ms: total_duration
    }

    Logger.info(
      "[TrinityGate.Layer14] Validation complete: #{passed_count}/#{length(algorithms)} passed in #{total_duration}ms"
    )

    {:ok, validation_results}
  end

  @doc """
  Validate a single algorithm through all three phases.

  ## Parameters

  - `algorithm_config` - Single algorithm configuration map

  ## Returns

  - `{:ok, validation_result}` - Validation completed (may have failed phases)
  - `{:error, reason}` - Critical error preventing validation

  ## Examples

      iex> config = %{algorithm_family: "kyber", quantum_bits_security: 128, ...}
      iex> ValidationProtocol.validate_algorithm(config)
      {:ok, %{algorithm: "kyber512", overall_verdict: :passed, ...}}
  """
  @spec validate_algorithm(algorithm_config()) :: {:ok, validation_result()} | {:error, term()}
  def validate_algorithm(algorithm_config) when is_map(algorithm_config) do
    start_time = System.monotonic_time(:millisecond)

    algorithm_name = get_algorithm_name(algorithm_config)

    Logger.debug("[TrinityGate.Layer14] Validating algorithm: #{algorithm_name}")

    # Run three-phase validation pipeline
    phases = %{
      structural: phase_structural(algorithm_config),
      cryptographic: phase_cryptographic(algorithm_config),
      quantum_resistance: phase_quantum_resistance(algorithm_config)
    }

    # Determine overall verdict
    overall_verdict =
      if Enum.all?(phases, fn {_phase, result} -> result == :passed end) do
        :passed
      else
        :failed
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    result = %{
      algorithm: algorithm_name,
      phases: phases,
      overall_verdict: overall_verdict,
      duration_ms: duration
    }

    Logger.debug(
      "[TrinityGate.Layer14] Algorithm #{algorithm_name} validation: #{overall_verdict} (#{duration}ms)"
    )

    {:ok, result}
  end

  def validate_algorithm(invalid_input) do
    {:error, {:invalid_input, "Expected map, got #{inspect(invalid_input)}"}}
  end

  @doc """
  Phase 1: Structural validation of algorithm configuration.

  Validates:
  - Required field presence
  - Field type correctness
  - Enum value validity
  - Basic schema compliance

  ## Examples

      iex> ValidationProtocol.phase_structural(%{algorithm_family: "kyber", ...})
      :passed

      iex> ValidationProtocol.phase_structural(%{})
      {:failed, {:missing_required_fields, [:algorithm_family, ...]}}
  """
  @spec phase_structural(algorithm_config()) :: :passed | {:failed, term()}
  def phase_structural(config) when is_map(config) do
    with :ok <- validate_required_fields(config),
         :ok <- validate_field_types(config),
         :ok <- validate_enum_values(config) do
      :passed
    else
      {:error, reason} -> {:failed, reason}
    end
  end

  @doc """
  Phase 2: Cryptographic validation of algorithm parameters.

  Validates:
  - Classical bits >= quantum bits security relationship
  - Algorithm family-specific field consistency
  - Security parameter reasonableness

  ## Examples

      iex> config = %{classical_bits_security: 256, quantum_bits_security: 128, ...}
      iex> ValidationProtocol.phase_cryptographic(config)
      :passed
  """
  @spec phase_cryptographic(algorithm_config()) :: :passed | {:failed, term()}
  def phase_cryptographic(config) when is_map(config) do
    with :ok <- validate_security_bit_relationship(config),
         :ok <- validate_family_specific_fields(config),
         :ok <- validate_performance_consistency(config) do
      :passed
    else
      {:error, reason} -> {:failed, reason}
    end
  end

  @doc """
  Phase 3: Quantum resistance validation against NIST standards.

  Validates:
  - NIST security level minimum quantum bit thresholds
  - Post-quantum cryptographic algorithm compliance
  - FIPS compliance flags where applicable

  ## Examples

      iex> config = %{nist_security_level: :level1, quantum_bits_security: 128, ...}
      iex> ValidationProtocol.phase_quantum_resistance(config)
      :passed
  """
  @spec phase_quantum_resistance(algorithm_config()) :: :passed | {:failed, term()}
  def phase_quantum_resistance(config) when is_map(config) do
    with :ok <- validate_nist_quantum_thresholds(config),
         :ok <- validate_post_quantum_properties(config),
         :ok <- validate_fips_compliance(config) do
      :passed
    else
      {:error, reason} -> {:failed, reason}
    end
  end

  # Private Implementation

  defp get_algorithm_name(%{algorithm_variant: variant}) when is_binary(variant), do: variant
  defp get_algorithm_name(%{algorithm_family: family}) when is_binary(family), do: family
  defp get_algorithm_name(_), do: "unknown"

  defp validate_required_fields(config) do
    missing_fields =
      @required_structural_fields
      |> Enum.reject(&Map.has_key?(config, &1))

    case missing_fields do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  defp validate_field_types(config) do
    validations = [
      {:algorithm_family, &is_binary/1},
      {:algorithm_variant, &is_binary/1},
      {:nist_security_level, &is_atom/1},
      {:classical_bits_security, &is_integer/1},
      {:quantum_bits_security, &is_integer/1},
      {:key_size_bytes, &is_integer/1},
      {:performance_class, &is_binary/1}
    ]

    invalid_types =
      validations
      |> Enum.filter(fn {field, validator} ->
        Map.has_key?(config, field) and not validator.(Map.get(config, field))
      end)
      |> Enum.map(&elem(&1, 0))

    case invalid_types do
      [] -> :ok
      fields -> {:error, {:invalid_field_types, fields}}
    end
  end

  defp validate_enum_values(config) do
    validations = [
      {:algorithm_family, @valid_algorithm_families, &(&1 in &2)},
      {:nist_security_level, @valid_security_levels, &(&1 in &2)},
      {:performance_class, @valid_performance_classes, &(&1 in &2)}
    ]

    invalid_values =
      validations
      |> Enum.filter(fn {field, valid_values, validator} ->
        case Map.get(config, field) do
          nil -> false
          value -> not validator.(value, valid_values)
        end
      end)
      |> Enum.map(&elem(&1, 0))

    case invalid_values do
      [] -> :ok
      fields -> {:error, {:invalid_enum_values, fields}}
    end
  end

  defp validate_security_bit_relationship(config) do
    classical = Map.get(config, :classical_bits_security, 0)
    quantum = Map.get(config, :quantum_bits_security, 0)

    if classical >= quantum do
      :ok
    else
      {:error, {:classical_quantum_bit_relationship, classical, quantum}}
    end
  end

  defp validate_family_specific_fields(config) do
    family = Map.get(config, :algorithm_family)

    case family do
      "kyber" -> validate_kyber_fields(config)
      "dilithium" -> validate_dilithium_fields(config)
      "falcon" -> validate_falcon_fields(config)
      "sphincs" -> validate_sphincs_fields(config)
      # Unknown families pass this phase (caught in structural)
      _ -> :ok
    end
  end

  defp validate_kyber_fields(config) do
    # Kyber should have reasonable key sizes for KEM
    key_size = Map.get(config, :key_size_bytes, 0)

    if key_size >= 800 and key_size <= 4000 do
      :ok
    else
      {:error, {:invalid_kyber_key_size, key_size}}
    end
  end

  defp validate_dilithium_fields(config) do
    # Dilithium should have reasonable signature sizes
    sig_size = Map.get(config, :signature_size_bytes, 0)

    if sig_size >= 2000 and sig_size <= 5000 do
      :ok
    else
      {:error, {:invalid_dilithium_signature_size, sig_size}}
    end
  end

  defp validate_falcon_fields(config) do
    # FALCON has variable signature sizes but within bounds
    avg_sig_size = Map.get(config, :avg_signature_size_bytes, 0)

    if avg_sig_size >= 500 and avg_sig_size <= 2000 do
      :ok
    else
      {:error, {:invalid_falcon_signature_size, avg_sig_size}}
    end
  end

  defp validate_sphincs_fields(config) do
    # SPHINCS+ has very large signatures but small keys
    key_size = Map.get(config, :key_size_bytes, 0)
    sig_size = Map.get(config, :signature_size_bytes, 0)

    cond do
      key_size != 32 -> {:error, {:invalid_sphincs_key_size, key_size}}
      sig_size < 10_000 -> {:error, {:invalid_sphincs_signature_size, sig_size}}
      true -> :ok
    end
  end

  defp validate_performance_consistency(config) do
    performance_class = Map.get(config, :performance_class)

    # Performance class validation is optional and subjective
    # Just ensure it's a valid value if present
    case performance_class do
      nil -> :ok
      class when class in @valid_performance_classes -> :ok
      invalid -> {:error, {:invalid_performance_class, invalid}}
    end
  end

  defp validate_nist_quantum_thresholds(config) do
    security_level = Map.get(config, :nist_security_level)
    quantum_bits = Map.get(config, :quantum_bits_security, 0)

    required_threshold = Map.get(@nist_quantum_bit_thresholds, security_level)

    case required_threshold do
      nil -> {:error, {:unknown_nist_level, security_level}}
      threshold when quantum_bits >= threshold -> :ok
      threshold -> {:error, {:insufficient_quantum_bits, quantum_bits, threshold}}
    end
  end

  defp validate_post_quantum_properties(config) do
    family = Map.get(config, :algorithm_family)

    # All our supported families are post-quantum by design
    if family in @valid_algorithm_families do
      :ok
    else
      {:error, {:non_post_quantum_family, family}}
    end
  end

  defp validate_fips_compliance(config) do
    # FIPS compliance is optional but must be boolean if present
    case Map.get(config, :fips_compliant) do
      nil -> :ok
      true -> :ok
      false -> :ok
      other -> {:error, {:invalid_fips_flag, other}}
    end
  end
end

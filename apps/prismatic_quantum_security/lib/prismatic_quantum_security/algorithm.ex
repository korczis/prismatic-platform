defmodule PrismaticQuantumSecurity.Algorithm do
  @moduledoc """
  Behaviour for self-registering post-quantum cryptographic algorithms.

  This module provides the foundation for quantum-safe algorithm implementations
  that automatically register themselves in the AlgorithmRegistry via @after_compile hooks.
  Pattern follows PrismaticAcademy.Topic and PrismaticDd.Source implementations.

  ## Algorithm Families

  - `:kem` - Key Exchange Mechanisms (Kyber)
  - `:signature` - Digital Signatures (Dilithium, FALCON)
  - `:hash_based` - Hash-based signatures (SPHINCS+)

  ## Security Levels (NIST Categories)

  - `:level1` - Equivalent to AES-128 (128-bit quantum security)
  - `:level3` - Equivalent to AES-192 (192-bit quantum security)
  - `:level5` - Equivalent to AES-256 (256-bit quantum security)

  ## Algorithm Standards

  - `:crystals_kyber` - FIPS 203 (Key Exchange)
  - `:crystals_dilithium` - FIPS 204 (Digital Signatures)
  - `:falcon` - NIST Round 3 (Compact signatures)
  - `:sphincs_plus` - NIST Round 3 (Hash-based signatures)

  ## Usage Pattern

      defmodule PrismaticQuantumSecurity.Algorithms.Kyber768 do
        use PrismaticQuantumSecurity.Algorithm

        register_algorithm(%{
          slug: "kyber768",
          name: "CRYSTALS-Kyber-768",
          family: :kem,
          standard: :crystals_kyber,
          security_level: :level3,
          nist_round: 3,
          public_key_bytes: 1184,
          secret_key_bytes: 2400,
          ciphertext_bytes: 1088,
          signature_bytes: nil,
          operations_per_second: 15_000,
          quantum_bits_security: 180,
          classical_bits_security: 180,
          suitable_for: [:key_exchange, :tls_replacement, :session_establishment]
        })

        @impl true
        def keypair, do: NIF.kyber768_keypair()

        @impl true
        def encapsulate(public_key), do: NIF.kyber768_encapsulate(public_key)

        @impl true
        def decapsulate(ciphertext, secret_key), do: NIF.kyber768_decapsulate(ciphertext, secret_key)
      end

  The `@after_compile` hook automatically registers the algorithm in AlgorithmRegistry.

  ## Algorithm Configuration Schema

      %{
        # Identification
        slug: String.t(),                    # Unique identifier ("kyber768")
        name: String.t(),                    # Human-readable name ("CRYSTALS-Kyber-768")
        family: :kem | :signature | :hash_based,
        standard: :crystals_kyber | :crystals_dilithium | :falcon | :sphincs_plus,
        security_level: :level1 | :level3 | :level5,

        # Standards compliance
        nist_round: pos_integer(),           # NIST standardization round
        fips_number: pos_integer() | nil,   # FIPS publication number (203, 204, etc.)

        # Key and signature sizes
        public_key_bytes: pos_integer(),
        secret_key_bytes: pos_integer(),
        ciphertext_bytes: pos_integer() | nil,    # KEM only
        signature_bytes: pos_integer() | nil,     # Signature algorithms only

        # Performance characteristics
        operations_per_second: pos_integer(),     # Benchmark baseline (updated by AlgorithmHealth)
        quantum_bits_security: pos_integer(),     # Quantum security level in bits
        classical_bits_security: pos_integer(),   # Classical security level in bits

        # Usage recommendations
        suitable_for: [atom()],              # [:key_exchange, :authentication, :certificates, ...]

        # Optional advanced configuration
        timing_variable: boolean(),          # FALCON has variable timing
        memory_requirements: pos_integer(),  # Estimated memory usage in bytes
        implementation_notes: String.t()    # Special considerations
      }
  """

  @type algorithm_family :: :kem | :signature | :hash_based
  @type security_level :: :level1 | :level3 | :level5
  @type algorithm_standard :: :crystals_kyber | :crystals_dilithium | :falcon | :sphincs_plus

  @type algorithm_config :: %{
          # Required fields
          slug: String.t(),
          name: String.t(),
          family: algorithm_family(),
          standard: algorithm_standard(),
          security_level: security_level(),
          nist_round: pos_integer(),
          public_key_bytes: pos_integer(),
          secret_key_bytes: pos_integer(),
          quantum_bits_security: pos_integer(),
          classical_bits_security: pos_integer(),
          suitable_for: [atom()],

          # Algorithm-specific fields
          ciphertext_bytes: pos_integer() | nil,
          signature_bytes: pos_integer() | nil,

          # Performance fields
          operations_per_second: pos_integer(),

          # Optional fields
          fips_number: pos_integer() | nil,
          timing_variable: boolean(),
          memory_requirements: pos_integer(),
          implementation_notes: String.t()
        }

  # Core algorithm operations
  @callback get_config() :: algorithm_config()
  @callback keypair() :: {:ok, {binary(), binary()}} | {:error, term()}

  # KEM-specific operations
  @callback encapsulate(binary()) :: {:ok, {binary(), binary()}} | {:error, term()}
  @callback decapsulate(binary(), binary()) :: {:ok, binary()} | {:error, term()}

  # Signature-specific operations
  @callback sign(binary(), binary()) :: {:ok, binary()} | {:error, term()}
  @callback verify(binary(), binary(), binary()) :: :ok | {:error, term()}

  # Optional: Health check and benchmarking
  @callback health_check() :: :ok | {:error, term()}
  @callback benchmark() :: {:ok, map()} | {:error, term()}

  @doc """
  Macro for using the Algorithm behaviour with default implementations.

  Provides default stubs for operations not supported by the algorithm family:
  - KEM algorithms get signature operation stubs
  - Signature algorithms get KEM operation stubs
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticQuantumSecurity.Algorithm
      import PrismaticQuantumSecurity.Algorithm, only: [register_algorithm: 1]

      # Default implementations for unsupported operations
      def sign(_msg, _sk), do: {:error, :not_a_signature_algorithm}
      def verify(_msg, _sig, _pk), do: {:error, :not_a_signature_algorithm}
      def encapsulate(_pk), do: {:error, :not_a_kem_algorithm}
      def decapsulate(_ct, _sk), do: {:error, :not_a_kem_algorithm}

      # Default health check
      def health_check do
        try do
          # Attempt to generate a keypair as health check
          case keypair() do
            {:ok, _} -> :ok
            {:error, reason} -> {:error, {:health_check_failed, reason}}
          end
        rescue
          error -> {:error, {:health_check_exception, error}}
        end
      end

      # Default benchmark stub
      def benchmark do
        {:error, :benchmark_not_implemented}
      end

      # Allow overriding default implementations
      defoverridable sign: 2,
                     verify: 3,
                     encapsulate: 1,
                     decapsulate: 2,
                     health_check: 0,
                     benchmark: 0
    end
  end

  @doc """
  Macro for registering an algorithm configuration.

  Sets the algorithm config as a module attribute and triggers @after_compile
  registration in AlgorithmRegistry.

  ## Example

      register_algorithm(%{
        slug: "kyber768",
        name: "CRYSTALS-Kyber-768",
        family: :kem,
        # ... complete config
      })
  """
  defmacro register_algorithm(config) do
    quote do
      @algorithm_config unquote(config)

      def get_config, do: @algorithm_config

      @after_compile PrismaticQuantumSecurity.Algorithm
    end
  end

  @doc """
  @after_compile hook that automatically registers algorithms in the registry.

  This is called automatically after a module using this behaviour is compiled.
  Extracts the algorithm configuration and registers it with AlgorithmRegistry.
  """
  def __after_compile__(_env, bytecode) do
    case extract_algorithm_config(bytecode) do
      {:ok, {module, config}} ->
        try do
          # Register the algorithm
          PrismaticQuantumSecurity.AlgorithmRegistry.register(module, config)
        rescue
          # Registry might not be started during compilation
          _ -> :ok
        end

      {:error, reason} ->
        require Logger

        Logger.warning(
          "[Algorithm] Failed to extract algorithm config from #{inspect(bytecode)}: #{inspect(reason)}"
        )
    end
  end

  @doc """
  Validate algorithm configuration against the schema.

  ## Examples

      :ok = PrismaticQuantumSecurity.Algorithm.validate_config(config)
      {:error, {:missing_fields, [:slug]}} = validate_config(%{})
  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(config) when is_map(config) do
    with :ok <- validate_required_fields(config),
         :ok <- validate_field_types(config),
         :ok <- validate_family_specific_fields(config),
         :ok <- validate_security_constraints(config) do
      :ok
    end
  end

  def validate_config(_), do: {:error, :invalid_config_type}

  # Private implementation

  defp extract_algorithm_config(bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :algorithm_config) do
          [config] when is_map(config) ->
            {:ok, {module, config}}

          _ ->
            {:error, :no_algorithm_config}
        end

      _ ->
        {:error, :invalid_bytecode}
    end
  end

  defp validate_required_fields(config) do
    required = [
      :slug,
      :name,
      :family,
      :standard,
      :security_level,
      :nist_round,
      :public_key_bytes,
      :secret_key_bytes,
      :quantum_bits_security,
      :classical_bits_security,
      :suitable_for
    ]

    missing = Enum.filter(required, fn field -> not Map.has_key?(config, field) end)

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_fields, fields}}
    end
  end

  defp validate_field_types(config) do
    type_validations = [
      {:slug, &is_binary/1},
      {:name, &is_binary/1},
      {:family, &(&1 in [:kem, :signature, :hash_based])},
      {:standard, &(&1 in [:crystals_kyber, :crystals_dilithium, :falcon, :sphincs_plus])},
      {:security_level, &(&1 in [:level1, :level3, :level5])},
      {:nist_round, &is_integer/1},
      {:public_key_bytes, &(is_integer(&1) and &1 > 0)},
      {:secret_key_bytes, &(is_integer(&1) and &1 > 0)},
      {:quantum_bits_security, &(is_integer(&1) and &1 > 0)},
      {:classical_bits_security, &(is_integer(&1) and &1 > 0)},
      {:suitable_for, &(is_list(&1) and length(&1) > 0)}
    ]

    Enum.reduce_while(type_validations, :ok, fn {field, validator}, _acc ->
      case Map.get(config, field) do
        nil ->
          {:cont, :ok}

        value ->
          if validator.(value) do
            {:cont, :ok}
          else
            {:halt, {:error, {:invalid_field_type, field, value}}}
          end
      end
    end)
  end

  defp validate_family_specific_fields(config) do
    family = Map.get(config, :family)

    case family do
      :kem ->
        validate_kem_fields(config)

      :signature ->
        validate_signature_fields(config)

      :hash_based ->
        validate_signature_fields(config)

      _ ->
        {:error, {:invalid_family, family}}
    end
  end

  defp validate_kem_fields(config) do
    case Map.get(config, :ciphertext_bytes) do
      bytes when is_integer(bytes) and bytes > 0 ->
        :ok

      nil ->
        {:error, {:missing_field, :ciphertext_bytes}}

      invalid ->
        {:error, {:invalid_field_type, :ciphertext_bytes, invalid}}
    end
  end

  defp validate_signature_fields(config) do
    case Map.get(config, :signature_bytes) do
      bytes when is_integer(bytes) and bytes > 0 ->
        :ok

      nil ->
        {:error, {:missing_field, :signature_bytes}}

      invalid ->
        {:error, {:invalid_field_type, :signature_bytes, invalid}}
    end
  end

  defp validate_security_constraints(config) do
    # Validate security level consistency
    security_level = Map.get(config, :security_level)
    quantum_bits = Map.get(config, :quantum_bits_security)
    classical_bits = Map.get(config, :classical_bits_security)

    expected_quantum_bits =
      case security_level do
        :level1 -> 128
        :level3 -> 192
        :level5 -> 256
      end

    cond do
      quantum_bits < expected_quantum_bits ->
        {:error, {:insufficient_quantum_security, quantum_bits, expected_quantum_bits}}

      classical_bits < quantum_bits ->
        {:error, {:insufficient_classical_security, classical_bits, quantum_bits}}

      true ->
        :ok
    end
  end
end

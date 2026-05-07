defmodule Prismatic.QuantumSecurity.Algorithms do
  @moduledoc """
  Post-Quantum Cryptographic Algorithms - Rust NIF Interface

  This module provides the Elixir interface to Rust-based NIST post-quantum
  cryptographic algorithm implementations through Native Implemented Functions (NIFs).

  ## Supported Algorithms

  - **CRYSTALS-Kyber**: Key Encapsulation Mechanism
  - **CRYSTALS-Dilithium**: Digital Signatures
  - **FALCON**: Compact Signatures
  - **SPHINCS+**: Hash-based Signatures

  ## Performance

  All algorithms are implemented in Rust for optimal performance:
  - Zero-copy binary operations where possible
  - Hardware acceleration when available
  - Comprehensive performance tracking
  - Automatic performance degradation detection

  ## Security

  All implementations are based on NIST-approved post-quantum algorithms:
  - Quantum resistance level: 256-bit equivalent
  - Formal mathematical security proofs available
  - Side-channel attack resistance
  - Constant-time implementations

  ## Usage

      # Initialize NIF
      :ok = Algorithms.init()

      # Kyber operations
      {:ok, pk, sk} = Algorithms.kyber_keygen()
      {:ok, ct, ss} = Algorithms.kyber_encaps(pk)
      {:ok, ss} = Algorithms.kyber_decaps(ct, sk)

      # Dilithium operations
      {:ok, pk, sk} = Algorithms.dilithium_keygen()
      {:ok, sig} = Algorithms.dilithium_sign(message, sk)
      {:ok, valid} = Algorithms.dilithium_verify(sig, message, pk)
  """

  use Rustler, otp_app: :prismatic, crate: "quantum_crypto"

  # --- Initialization ---

  @doc """
  Initializes the quantum cryptography NIF.

  Must be called before using any cryptographic operations.
  """
  @spec init() :: :ok | {:error, term()}
  def init(), do: :erlang.nif_error(:nif_not_loaded)

  # --- CRYSTALS-Kyber (Key Encapsulation Mechanism) ---

  @doc """
  Generates a Kyber-1024 keypair.

  Returns a public key and secret key for use in key encapsulation.
  Provides 256-bit quantum security level.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.kyber_keygen()
      iex> is_binary(pk) and is_binary(sk)
      true
      iex> byte_size(pk) == 1568
      true
      iex> byte_size(sk) == 3168
      true
  """
  @spec kyber_keygen() :: {:ok, binary(), binary()} | {:error, term()}
  def kyber_keygen(), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Encapsulates a shared secret using Kyber public key.

  Takes a public key and returns a ciphertext and shared secret.
  The ciphertext can be transmitted and the shared secret used for encryption.

  ## Examples

      iex> {:ok, pk, _sk} = Algorithms.kyber_keygen()
      iex> {:ok, ct, ss} = Algorithms.kyber_encaps(pk)
      iex> is_binary(ct) and is_binary(ss)
      true
      iex> byte_size(ct) == 1568
      true
      iex> byte_size(ss) == 32
      true
  """
  @spec kyber_encaps(binary()) :: {:ok, binary(), binary()} | {:error, term()}
  def kyber_encaps(_public_key), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Decapsulates a shared secret using Kyber secret key.

  Takes a ciphertext and secret key, returns the shared secret.
  The shared secret should match the one from encapsulation.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.kyber_keygen()
      iex> {:ok, ct, ss1} = Algorithms.kyber_encaps(pk)
      iex> {:ok, ss2} = Algorithms.kyber_decaps(ct, sk)
      iex> ss1 == ss2
      true
  """
  @spec kyber_decaps(binary(), binary()) :: {:ok, binary()} | {:error, term()}
  def kyber_decaps(_ciphertext, _secret_key), do: :erlang.nif_error(:nif_not_loaded)

  # --- CRYSTALS-Dilithium (Digital Signatures) ---

  @doc """
  Generates a Dilithium-5 keypair.

  Returns a public key and secret key for digital signature operations.
  Provides 256-bit quantum security level.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.dilithium_keygen()
      iex> is_binary(pk) and is_binary(sk)
      true
      iex> byte_size(pk) == 2592
      true
      iex> byte_size(sk) == 4864
      true
  """
  @spec dilithium_keygen() :: {:ok, binary(), binary()} | {:error, term()}
  def dilithium_keygen(), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Signs a message using Dilithium secret key.

  Takes a message and secret key, returns a digital signature.
  The signature can be verified using the corresponding public key.

  ## Examples

      iex> {:ok, _pk, sk} = Algorithms.dilithium_keygen()
      iex> {:ok, sig} = Algorithms.dilithium_sign("hello world", sk)
      iex> is_binary(sig)
      true
      iex> byte_size(sig) > 0
      true
  """
  @spec dilithium_sign(binary(), binary()) :: {:ok, binary()} | {:error, term()}
  def dilithium_sign(_message, _secret_key), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Verifies a Dilithium signature.

  Takes a signature, message, and public key. Returns true if valid.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.dilithium_keygen()
      iex> message = "hello world"
      iex> {:ok, sig} = Algorithms.dilithium_sign(message, sk)
      iex> {:ok, valid} = Algorithms.dilithium_verify(sig, message, pk)
      iex> valid
      true
  """
  @spec dilithium_verify(binary(), binary(), binary()) :: {:ok, boolean()} | {:error, term()}
  def dilithium_verify(_signature, _message, _public_key), do: :erlang.nif_error(:nif_not_loaded)

  # --- FALCON (Compact Signatures) ---

  @doc """
  Generates a FALCON-1024 keypair.

  Returns a public key and secret key for digital signature operations.
  FALCON provides compact signatures with 256-bit quantum security.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.falcon_keygen()
      iex> is_binary(pk) and is_binary(sk)
      true
      iex> byte_size(pk) == 1793
      true
      iex> byte_size(sk) == 2305
      true
  """
  @spec falcon_keygen() :: {:ok, binary(), binary()} | {:error, term()}
  def falcon_keygen(), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Signs a message using FALCON secret key.

  Takes a message and secret key, returns a compact digital signature.
  FALCON signatures are significantly smaller than other post-quantum schemes.

  ## Examples

      iex> {:ok, _pk, sk} = Algorithms.falcon_keygen()
      iex> {:ok, sig} = Algorithms.falcon_sign("hello world", sk)
      iex> is_binary(sig)
      true
      iex> byte_size(sig) < 1500  # Compact signature
      true
  """
  @spec falcon_sign(binary(), binary()) :: {:ok, binary()} | {:error, term()}
  def falcon_sign(_message, _secret_key), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Verifies a FALCON signature.

  Takes a signature, message, and public key. Returns true if valid.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.falcon_keygen()
      iex> message = "hello world"
      iex> {:ok, sig} = Algorithms.falcon_sign(message, sk)
      iex> {:ok, valid} = Algorithms.falcon_verify(sig, message, pk)
      iex> valid
      true
  """
  @spec falcon_verify(binary(), binary(), binary()) :: {:ok, boolean()} | {:error, term()}
  def falcon_verify(_signature, _message, _public_key), do: :erlang.nif_error(:nif_not_loaded)

  # --- SPHINCS+ (Hash-based Signatures) ---

  @doc """
  Generates a SPHINCS+ keypair using SHA2-256f variant.

  Returns a public key and secret key for digital signature operations.
  SPHINCS+ provides conservative security based on hash functions.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.sphincs_keygen()
      iex> is_binary(pk) and is_binary(sk)
      true
      iex> byte_size(pk) == 32
      true
      iex> byte_size(sk) == 64
      true
  """
  @spec sphincs_keygen() :: {:ok, binary(), binary()} | {:error, term()}
  def sphincs_keygen(), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Signs a message using SPHINCS+ secret key.

  Takes a message and secret key, returns a digital signature.
  SPHINCS+ signatures are large but provide conservative security guarantees.

  ## Examples

      iex> {:ok, _pk, sk} = Algorithms.sphincs_keygen()
      iex> {:ok, sig} = Algorithms.sphincs_sign("hello world", sk)
      iex> is_binary(sig)
      true
      iex> byte_size(sig) > 10000  # Large signature
      true
  """
  @spec sphincs_sign(binary(), binary()) :: {:ok, binary()} | {:error, term()}
  def sphincs_sign(_message, _secret_key), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Verifies a SPHINCS+ signature.

  Takes a signature, message, and public key. Returns true if valid.

  ## Examples

      iex> {:ok, pk, sk} = Algorithms.sphincs_keygen()
      iex> message = "hello world"
      iex> {:ok, sig} = Algorithms.sphincs_sign(message, sk)
      iex> {:ok, valid} = Algorithms.sphincs_verify(sig, message, pk)
      iex> valid
      true
  """
  @spec sphincs_verify(binary(), binary(), binary()) :: {:ok, boolean()} | {:error, term()}
  def sphincs_verify(_signature, _message, _public_key), do: :erlang.nif_error(:nif_not_loaded)

  # --- Performance and Validation ---

  @doc """
  Gets performance metrics for all cryptographic operations.

  Returns detailed timing and operation count statistics for monitoring
  and performance optimization.

  ## Returns

  List of tuples with:
  - Operation name (string)
  - Performance data: {operation_count, total_time_ns, average_time_ns, last_updated_timestamp}

  ## Examples

      iex> metrics = Algorithms.get_performance_metrics()
      iex> is_list(metrics)
      true
  """
  @spec get_performance_metrics() :: [{String.t(), {non_neg_integer(), non_neg_integer(), non_neg_integer(), non_neg_integer()}}]
  def get_performance_metrics(), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Validates quantum resistance levels of all algorithms.

  Returns the quantum security level (in bits) for each algorithm.
  All algorithms should provide at least 256-bit quantum security.

  ## Examples

      iex> {:ok, levels} = Algorithms.validate_quantum_resistance()
      iex> is_list(levels)
      true
      iex> Enum.all?(levels, fn {_alg, level} -> level >= 256 end)
      true
  """
  @spec validate_quantum_resistance() :: {:ok, [{String.t(), non_neg_integer()}]} | {:error, term()}
  def validate_quantum_resistance(), do: :erlang.nif_error(:nif_not_loaded)

  # --- Utility Functions ---

  @doc """
  Gets the expected key sizes for each algorithm.

  Useful for validation and memory allocation planning.
  """
  @spec get_key_sizes() :: %{
    kyber: %{public_key: non_neg_integer(), secret_key: non_neg_integer(), ciphertext: non_neg_integer(), shared_secret: non_neg_integer()},
    dilithium: %{public_key: non_neg_integer(), secret_key: non_neg_integer(), signature_max: non_neg_integer()},
    falcon: %{public_key: non_neg_integer(), secret_key: non_neg_integer(), signature_max: non_neg_integer()},
    sphincs: %{public_key: non_neg_integer(), secret_key: non_neg_integer(), signature: non_neg_integer()}
  }
  def get_key_sizes do
    %{
      kyber: %{
        public_key: 1568,
        secret_key: 3168,
        ciphertext: 1568,
        shared_secret: 32
      },
      dilithium: %{
        public_key: 2592,
        secret_key: 4864,
        signature_max: 4627  # Variable size, this is maximum
      },
      falcon: %{
        public_key: 1793,
        secret_key: 2305,
        signature_max: 1330  # Variable size, this is maximum
      },
      sphincs: %{
        public_key: 32,
        secret_key: 64,
        signature: 17_088  # Fixed size for SHA2-256f variant
      }
    }
  end

  @doc """
  Validates that binary data matches expected size for algorithm/operation.

  Useful for input validation before calling cryptographic operations.
  """
  @spec validate_size(binary(), atom(), atom()) :: :ok | {:error, {:invalid_size, expected: non_neg_integer(), actual: non_neg_integer()}}
  def validate_size(data, algorithm, key_type) do
    key_sizes = get_key_sizes()
    expected_size = get_in(key_sizes, [algorithm, key_type])

    if expected_size && byte_size(data) != expected_size do
      {:error, {:invalid_size, expected: expected_size, actual: byte_size(data)}}
    else
      :ok
    end
  end

  @doc """
  Gets the quantum security level for each algorithm.

  All algorithms provide equivalent security to 256-bit symmetric keys
  against quantum computer attacks.
  """
  @spec get_security_levels() :: %{atom() => non_neg_integer()}
  def get_security_levels do
    %{
      kyber: 256,
      dilithium: 256,
      falcon: 256,
      sphincs: 256
    }
  end

  @doc """
  Checks if the NIF is properly loaded and algorithms are available.

  Returns true if all cryptographic operations are available.
  """
  @spec available?() :: boolean()
  def available? do
    try do
      case init() do
        :ok -> true
        _ -> false
      end
    rescue
      _ -> false
    end
  end
end

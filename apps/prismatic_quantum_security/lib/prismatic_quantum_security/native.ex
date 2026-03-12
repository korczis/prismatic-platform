defmodule PrismaticQuantumSecurity.Native do
  @moduledoc """
  Native Interface Functions (NIF) for post-quantum cryptography.

  This module provides the Elixir interface to Rust-implemented
  post-quantum cryptographic algorithms including CRYSTALS-Kyber,
  CRYSTALS-Dilithium, FALCON, and SPHINCS+.

  ## Security Features

  - **Memory Safety**: Rust implementation prevents buffer overflows
  - **Constant Time**: Algorithms resist timing attacks
  - **Secure Cleanup**: Automatic zeroization of sensitive data
  - **High Performance**: Native code for cryptographic operations

  ## Supported Algorithms

  ### Key Encapsulation (KEM)
  - Kyber512 (NIST Level 1)
  - Kyber768 (NIST Level 3)
  - Kyber1024 (NIST Level 5)

  ### Digital Signatures
  - Dilithium2 (NIST Level 1)
  - Dilithium3 (NIST Level 3)
  - Dilithium5 (NIST Level 5)
  - FALCON-512, FALCON-1024
  - SPHINCS+ (SHA-256, SHAKE-256)

  ## Usage

      # Initialize the quantum crypto system
      :ok = PrismaticQuantumSecurity.Native.initialize()

      # Generate a key pair
      {public_key, private_key} = PrismaticQuantumSecurity.Native.generate_keypair("kyber768")

      # Encrypt data
      {ciphertext, shared_secret} = PrismaticQuantumSecurity.Native.encrypt("kyber768", public_key, plaintext)

      # Sign data
      signature = PrismaticQuantumSecurity.Native.sign("dilithium3", private_key, message)

      # Verify signature
      true = PrismaticQuantumSecurity.Native.verify("dilithium3", public_key, message, signature)
  """

  require Logger
  @on_load :load_nif

  @doc false
  def load_nif do
    # Graceful fallback when NIF unavailable (precompiled mode)
    nif_file =
      ~c"#{:code.priv_dir(:prismatic_quantum_security)}/native/libprismatic_quantum_native"

    case :erlang.load_nif(nif_file, 0) do
      :ok ->
        :ok

      {:error, {:load_failed, _reason}} ->
        # Expected in precompiled mode - NIF functions will use fallback implementations
        :ok

      {:error, reason} ->
        Logger.warning(
          "[QuantumSecurity] NIF load failed (#{inspect(reason)}), falling back to precompiled mode"
        )

        :ok
    end
  end

  # NIF function stubs - will be replaced by Rust implementations

  @doc """
  Initialize the quantum cryptography system.

  Must be called before using any cryptographic functions.
  Sets up entropy sources and validates system security.

  ## Examples

      iex> PrismaticQuantumSecurity.Native.initialize()
      :ok
  """
  @spec initialize() :: :ok | {:error, atom()}
  def initialize, do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Get list of supported algorithms with metadata.

  Returns a list of {algorithm_name, metadata} tuples containing
  information about security levels, key sizes, and performance.

  ## Examples

      iex> PrismaticQuantumSecurity.Native.list_algorithms()
      [
        {"kyber512", %{security_level: "medium", key_size: 1632}},
        {"dilithium2", %{security_level: "medium", signature_size: 2420}},
        ...
      ]
  """
  @spec list_algorithms() :: [{String.t(), map()}]
  def list_algorithms, do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Generate a cryptographic key pair for the specified algorithm.

  ## Parameters

  - `algorithm` - Algorithm name (e.g., "kyber768", "dilithium3")

  ## Returns

  `{public_key, private_key}` tuple of binary key data

  ## Examples

      iex> {pub_key, priv_key} = PrismaticQuantumSecurity.Native.generate_keypair("kyber512")
      iex> is_binary(pub_key) and is_binary(priv_key)
      true
  """
  @spec generate_keypair(String.t()) :: {binary(), binary()} | {:error, atom()}
  def generate_keypair(_algorithm), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Encrypt data using post-quantum key encapsulation.

  Uses hybrid encryption: KEM for key exchange + symmetric encryption for data.

  ## Parameters

  - `algorithm` - KEM algorithm ("kyber512", "kyber768", "kyber1024")
  - `public_key` - Recipient's public key
  - `plaintext` - Data to encrypt

  ## Returns

  `{ciphertext, shared_secret}` tuple

  ## Examples

      iex> {pub_key, _priv_key} = PrismaticQuantumSecurity.Native.generate_keypair("kyber768")
      iex> {ciphertext, shared_secret} = PrismaticQuantumSecurity.Native.encrypt("kyber768", pub_key, "hello")
      iex> is_binary(ciphertext) and is_binary(shared_secret)
      true
  """
  @spec encrypt(String.t(), binary(), binary()) :: {binary(), binary()} | {:error, atom()}
  def encrypt(_algorithm, _public_key, _plaintext), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Decrypt data using post-quantum key encapsulation.

  Recovers the shared secret and plaintext from ciphertext.

  ## Parameters

  - `algorithm` - KEM algorithm ("kyber512", "kyber768", "kyber1024")
  - `private_key` - Recipient's private key
  - `ciphertext` - Encrypted data

  ## Returns

  Decrypted plaintext as binary

  ## Examples

      iex> {pub_key, priv_key} = PrismaticQuantumSecurity.Native.generate_keypair("kyber512")
      iex> {ciphertext, _secret} = PrismaticQuantumSecurity.Native.encrypt("kyber512", pub_key, "test")
      iex> plaintext = PrismaticQuantumSecurity.Native.decrypt("kyber512", priv_key, ciphertext)
      iex> is_binary(plaintext)
      true
  """
  @spec decrypt(String.t(), binary(), binary()) :: binary() | {:error, atom()}
  def decrypt(_algorithm, _private_key, _ciphertext), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Sign data using post-quantum digital signatures.

  Creates an unforgeable signature that can be verified with the public key.

  ## Parameters

  - `algorithm` - Signature algorithm ("dilithium2", "dilithium3", "dilithium5", "falcon512", etc.)
  - `private_key` - Signer's private key
  - `message` - Data to sign

  ## Returns

  Digital signature as binary

  ## Examples

      iex> {pub_key, priv_key} = PrismaticQuantumSecurity.Native.generate_keypair("dilithium2")
      iex> signature = PrismaticQuantumSecurity.Native.sign("dilithium2", priv_key, "document")
      iex> is_binary(signature)
      true
  """
  @spec sign(String.t(), binary(), binary()) :: binary() | {:error, atom()}
  def sign(_algorithm, _private_key, _message), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Verify digital signature using post-quantum algorithms.

  Validates that the signature was created by the holder of the private key.

  ## Parameters

  - `algorithm` - Signature algorithm used for signing
  - `public_key` - Signer's public key
  - `message` - Original signed data
  - `signature` - Digital signature to verify

  ## Returns

  `true` if signature is valid, `false` otherwise

  ## Examples

      iex> {pub_key, priv_key} = PrismaticQuantumSecurity.Native.generate_keypair("falcon512")
      iex> signature = PrismaticQuantumSecurity.Native.sign("falcon512", priv_key, "contract")
      iex> PrismaticQuantumSecurity.Native.verify("falcon512", pub_key, "contract", signature)
      true
  """
  @spec verify(String.t(), binary(), binary(), binary()) :: boolean() | {:error, atom()}
  def verify(_algorithm, _public_key, _message, _signature),
    do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Benchmark algorithm performance.

  Measures key generation, encryption/decryption, and signing/verification
  performance for the specified algorithm and iteration count.

  ## Parameters

  - `algorithm` - Algorithm to benchmark
  - `iterations` - Number of operations to perform

  ## Returns

  Map with performance metrics in milliseconds

  ## Examples

      iex> metrics = PrismaticQuantumSecurity.Native.benchmark_algorithm("kyber768", 100)
      iex> Map.has_key?(metrics, "keygen_ms")
      true
  """
  @spec benchmark_algorithm(String.t(), pos_integer()) :: map() | {:error, atom()}
  def benchmark_algorithm(_algorithm, _iterations), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Get system entropy quality statistics.

  Returns metrics about the random number generation system including
  entropy sources, quality tests, and generation statistics.

  ## Returns

  Map with entropy statistics

  ## Examples

      iex> stats = PrismaticQuantumSecurity.Native.entropy_stats()
      iex> Map.has_key?(stats, "bytes_generated")
      true
  """
  @spec entropy_stats() :: map() | {:error, atom()}
  def entropy_stats, do: :erlang.nif_error(:nif_not_loaded)
end

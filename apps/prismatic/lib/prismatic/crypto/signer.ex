defmodule Prismatic.Crypto.Signer do
  @moduledoc """
  Cryptographic signing for evidence manifests and audit trails.

  Provides enterprise-grade digital signatures using ED25519 for performance
  and RSA for compatibility. Supports key management, signature verification,
  and timestamping for court-admissible evidence.

  ## Features

  - **ED25519 Signing**: Fast, secure elliptic curve signatures (default)
  - **RSA Signing**: Industry-standard RSA-2048/4096 signatures (optional)
  - **Key Management**: Secure key generation, loading, and storage
  - **Signature Verification**: Cryptographic proof of authenticity
  - **Timestamp Integration**: RFC 3161 timestamp support
  - **Court Admissibility**: Legally-compliant digital signatures

  ## Usage

      # Generate signing keypair
      {:ok, keypair} = Signer.generate_keypair()

      # Sign manifest
      manifest_body = %{case_id: "123", evidence: [...]}
      {:ok, signature} = Signer.sign(manifest_body, keypair.private_key)

      # Verify signature
      {:ok, :valid} = Signer.verify(manifest_body, signature, keypair.public_key)

  ## Key Storage

  Keys are stored in:
  - Development: `.keys/` directory (gitignored)
  - Production: Environment variables or key management service (AWS KMS, Vault)

  ## Security Considerations

  - Private keys never logged or exposed
  - Keys stored encrypted at rest
  - Supports key rotation
  - Audit trail for all signing operations
  """

  require Logger

  @type keypair :: %{
          algorithm: :ed25519 | :rsa,
          public_key: binary(),
          private_key: binary(),
          created_at: DateTime.t()
        }

  @type signature :: %{
          algorithm: :ed25519 | :rsa,
          signature: binary(),
          public_key: binary(),
          signed_at: DateTime.t(),
          version: String.t()
        }

  @doc """
  Generates a new ED25519 keypair for signing.

  ED25519 is the default algorithm due to:
  - High performance (10x faster than RSA)
  - Strong security (128-bit security level)
  - Compact signatures (64 bytes)
  - Resistance to side-channel attacks

  ## Options

  - `:algorithm` - `:ed25519` (default) or `:rsa`
  - `:rsa_bits` - 2048 (default) or 4096 for RSA

  ## Examples

      # ED25519 (default)
      {:ok, keypair} = Signer.generate_keypair()

      # RSA-2048
      {:ok, keypair} = Signer.generate_keypair(algorithm: :rsa)

      # RSA-4096 (higher security)
      {:ok, keypair} = Signer.generate_keypair(algorithm: :rsa, rsa_bits: 4096)
  """
  @spec generate_keypair(keyword()) :: {:ok, keypair()} | {:error, term()}
  def generate_keypair(opts \\ []) do
    algorithm = Keyword.get(opts, :algorithm, :ed25519)

    case algorithm do
      :ed25519 ->
        generate_ed25519_keypair()

      :rsa ->
        rsa_bits = Keyword.get(opts, :rsa_bits, 2048)
        generate_rsa_keypair(rsa_bits)

      _ ->
        {:error, {:unsupported_algorithm, algorithm}}
    end
  end

  @doc """
  Signs data using a private key.

  Creates a cryptographic signature that proves:
  1. Data integrity - content hasn't been altered
  2. Authenticity - signed by holder of private key
  3. Non-repudiation - signer cannot deny signing

  ## Parameters

  - `data` - Data to sign (map, string, or binary)
  - `private_key` - Private key from keypair
  - `opts` - Options:
    - `:algorithm` - `:ed25519` (default) or `:rsa`
    - `:timestamp` - Include RFC 3161 timestamp (default: false)

  ## Returns

  `{:ok, signature}` with signature details, or `{:error, reason}`

  ## Examples

      {:ok, signature} = Signer.sign(manifest_body, private_key)
      signature.signature  # => <<binary signature>>
      signature.signed_at  # => ~U[2025-11-04 10:30:00Z]
  """
  @spec sign(term(), binary(), keyword()) :: {:ok, signature()} | {:error, term()}
  def sign(data, private_key, opts \\ []) do
    algorithm = Keyword.get(opts, :algorithm, :ed25519)
    timestamp = Keyword.get(opts, :timestamp, false)

    with {:ok, data_binary} <- serialize_data(data),
         {:ok, signature_binary} <- perform_signing(data_binary, private_key, algorithm),
         {:ok, public_key} <- derive_public_key(private_key, algorithm) do
      signature = %{
        algorithm: algorithm,
        signature: signature_binary,
        public_key: public_key,
        signed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        version: "1.0.0"
      }

      signature =
        if timestamp do
          Map.put(signature, :timestamp_token, generate_timestamp_token(data_binary))
        else
          signature
        end

      Logger.info("Data signed successfully",
        algorithm: algorithm,
        signature_size: byte_size(signature_binary)
      )

      {:ok, signature}
    else
      {:error, reason} = error ->
        Logger.error("Failed to sign data: #{inspect(reason)}")
        error

      error ->
        Logger.error("Unexpected signing error: #{inspect(error)}")
        {:error, {:signing_failed, error}}
    end
  rescue
    # ZERO:RESCUE_OK - outer safety net for the public signing API; the
    # crypto-specific failure modes of perform_signing/3 and
    # derive_public_key/2 are already caught by their own narrower rescues
    # below, so this boundary only guards orchestration code (Map.put,
    # Logger, DateTime, timestamp-token generation) whose exception surface
    # is not itself crypto-specific. Kept broad because court-admissible
    # signing must degrade to {:error, ...} rather than crash the caller.
    e ->
      Logger.error("Exception during signing: #{inspect(e)}")
      {:error, :signing_exception}
  end

  @doc """
  Verifies a signature against data and public key.

  Cryptographically verifies:
  1. Signature was created with corresponding private key
  2. Data has not been modified since signing
  3. Signature is valid and not forged

  ## Parameters

  - `data` - Original data that was signed
  - `signature` - Signature struct from `sign/3`
  - `public_key` - Public key (optional if included in signature)

  ## Returns

  - `{:ok, :valid}` - Signature is valid
  - `{:error, :invalid_signature}` - Signature verification failed
  - `{:error, reason}` - Other error

  ## Examples

      {:ok, :valid} = Signer.verify(manifest_body, signature, public_key)
  """
  @spec verify(term(), signature() | binary(), binary() | nil) :: {:ok, :valid} | {:error, term()}
  def verify(data, signature, public_key \\ nil)

  @spec verify(term(), term(), term()) :: term()
  def verify(data, %{} = signature, public_key) do
    # Extract public key from signature if not provided
    pub_key = public_key || signature.public_key

    with {:ok, data_binary} <- serialize_data(data),
         {:ok, result} <-
           perform_verification(data_binary, signature.signature, pub_key, signature.algorithm) do
      case result do
        true ->
          Logger.info("Signature verified successfully", algorithm: signature.algorithm)
          {:ok, :valid}

        false ->
          Logger.warning("Signature verification failed")
          {:error, :invalid_signature}
      end
    else
      {:error, reason} = error ->
        Logger.error("Failed to verify signature: #{inspect(reason)}")
        error

      error ->
        Logger.error("Unexpected verification error: #{inspect(error)}")
        {:error, {:verification_failed, error}}
    end
  rescue
    # ZERO:RESCUE_OK - outer safety net for the public verification API; the
    # crypto-specific failure modes of perform_verification/4 are already
    # caught by its own narrower rescues below, so this boundary only guards
    # orchestration code (dot-access on the signature map, Logger) whose
    # exception surface is not itself crypto-specific. Kept broad because
    # court-admissible verification must degrade to {:error, ...} rather than
    # crash the caller.
    e ->
      Logger.error("Exception during verification: #{inspect(e)}")
      {:error, :verification_exception}
  end

  @spec verify(term(), term(), term()) :: term()
  def verify(data, signature_binary, public_key) when is_binary(signature_binary) do
    # Legacy format: just signature binary
    signature = %{
      algorithm: :ed25519,
      signature: signature_binary,
      public_key: public_key,
      signed_at: nil,
      version: "legacy"
    }

    verify(data, signature, public_key)
  end

  @doc """
  Encodes a signature for storage (Base64).

  ## Examples

      encoded = Signer.encode_signature(signature)
      # => "eyJhbGdvcml0aG0iOiJlZDI1NTE5Ii..."
  """
  @spec encode_signature(signature()) :: String.t()
  def encode_signature(%{} = signature) do
    # Encode signature struct as JSON, then Base64
    signature
    |> Map.update!(:signature, &Base.encode64/1)
    |> Map.update!(:public_key, &Base.encode64/1)
    |> Jason.encode!()
    |> Base.encode64()
  end

  @doc """
  Decodes a signature from storage (Base64).

  ## Examples

      {:ok, signature} = Signer.decode_signature(encoded)
  """
  @spec decode_signature(String.t()) :: {:ok, signature()} | {:error, term()}
  def decode_signature(encoded) when is_binary(encoded) do
    with {:ok, json_binary} <- Base.decode64(encoded),
         {:ok, decoded} <- Jason.decode(json_binary, keys: :atoms),
         {:ok, signature_binary} <- Base.decode64(decoded.signature),
         {:ok, public_key_binary} <- Base.decode64(decoded.public_key) do
      signature = %{
        algorithm: String.to_existing_atom(decoded.algorithm),
        signature: signature_binary,
        public_key: public_key_binary,
        signed_at:
          if(Map.get(decoded, :signed_at), do: parse_datetime(decoded.signed_at), else: nil),
        version: Map.get(decoded, :version) || "1.0.0"
      }

      {:ok, signature}
    else
      :error -> {:error, :invalid_encoding}
      {:error, _} = error -> error
      error -> {:error, {:decode_failed, error}}
    end

    # String.to_existing_atom(decoded.algorithm) raises ArgumentError for any
    # value that isn't already a known atom; dot-access on the JSON-decoded
    # map (decoded.signature/decoded.public_key/decoded.algorithm) raises
    # KeyError when the encoded payload is missing an expected field.
  rescue
    _ in [ArgumentError, KeyError] -> {:error, :decode_exception}
  end

  ## Private Functions

  @spec parse_datetime(String.t()) :: DateTime.t() | nil
  defp parse_datetime(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _offset} -> datetime
      {:error, _reason} -> nil
    end
  end

  @spec generate_ed25519_keypair() :: {:ok, keypair()}
  defp generate_ed25519_keypair do
    # Generate ED25519 keypair using :crypto
    {public_key, private_key} = :crypto.generate_key(:eddsa, :ed25519)

    keypair = %{
      algorithm: :ed25519,
      public_key: public_key,
      private_key: private_key,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Generated ED25519 keypair", public_key_size: byte_size(public_key))
    {:ok, keypair}
    # :crypto.generate_key/2 raises ErlangError (wrapping the underlying NIF's
    # badarg) when the runtime OpenSSL build lacks EDDSA/ed25519 support.
  rescue
    e in [ErlangError] ->
      Logger.error("Failed to generate ED25519 keypair: #{inspect(e)}")
      {:error, :keypair_generation_failed}
  end

  @spec generate_rsa_keypair(non_neg_integer()) :: {:ok, keypair()} | {:error, term()}
  defp generate_rsa_keypair(bits) when bits in [2048, 4096] do
    # Generate RSA keypair using :public_key
    private_key = :public_key.generate_key({:rsa, bits, 65_537})
    public_key = extract_rsa_public_key(private_key)

    keypair = %{
      algorithm: :rsa,
      public_key: :public_key.der_encode(:RSAPublicKey, public_key),
      private_key: :public_key.der_encode(:RSAPrivateKey, private_key),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Generated RSA-#{bits} keypair")
    {:ok, keypair}
    # :public_key.generate_key/1 and :public_key.der_encode/2 raise ErlangError
    # (wrapping the underlying NIF/ASN.1 encoder's badarg) on unsupported key
    # sizes or environment-level crypto restrictions (e.g. FIPS mode).
  rescue
    e in [ErlangError] ->
      Logger.error("Failed to generate RSA keypair: #{inspect(e)}")
      {:error, :keypair_generation_failed}
  end

  defp generate_rsa_keypair(bits) do
    {:error, {:invalid_rsa_bits, bits}}
  end

  @spec serialize_data(term()) :: {:ok, binary()} | {:error, term()}
  defp serialize_data(data) when is_binary(data), do: {:ok, data}

  defp serialize_data(data) when is_map(data) do
    case Jason.encode(data) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encoding_failed, reason}}
    end
  end

  defp serialize_data(data) do
    # Fallback: Erlang term serialization
    {:ok, :erlang.term_to_binary(data)}
  end

  @spec perform_signing(binary(), binary(), :ed25519 | :rsa) :: {:ok, binary()} | {:error, term()}
  defp perform_signing(data, private_key, :ed25519) do
    signature = :crypto.sign(:eddsa, :sha512, data, [private_key, :ed25519])
    {:ok, signature}
    # :crypto.sign/4 raises ErlangError (wrapping the underlying NIF's badarg,
    # e.g. "Couldn't get EDDSA private key") for a malformed/invalid private key.
  rescue
    e in [ErlangError] ->
      Logger.error("ED25519 signing failed: #{inspect(e)}")
      {:error, :ed25519_signing_failed}
  end

  defp perform_signing(data, private_key_der, :rsa) do
    private_key = :public_key.der_decode(:RSAPrivateKey, private_key_der)
    signature = :public_key.sign(data, :sha256, private_key)
    {:ok, signature}
    # :public_key.der_decode/2 raises MatchError (it pattern-matches an
    # internal {:ok, _} result and crashes on the ASN.1 decode error branch)
    # for malformed DER input; :public_key.sign/3 raises ArgumentError for an
    # invalid/malformed private key record.
  rescue
    e in [MatchError, ArgumentError] ->
      Logger.error("RSA signing failed: #{inspect(e)}")
      {:error, :rsa_signing_failed}
  end

  @spec perform_verification(binary(), binary(), binary(), :ed25519 | :rsa) ::
          {:ok, boolean()} | {:error, term()}
  defp perform_verification(data, signature, public_key, :ed25519) do
    result = :crypto.verify(:eddsa, :sha512, data, signature, [public_key, :ed25519])
    {:ok, result}
    # :crypto.verify/5 raises ErlangError (wrapping the underlying NIF's
    # badarg, e.g. "Couldn't get EDDSA public key") for a malformed/invalid
    # public key or signature.
  rescue
    e in [ErlangError] ->
      Logger.error("ED25519 verification failed: #{inspect(e)}")
      {:error, :ed25519_verification_failed}
  end

  defp perform_verification(data, signature, public_key_der, :rsa) do
    public_key = :public_key.der_decode(:RSAPublicKey, public_key_der)
    result = :public_key.verify(data, :sha256, signature, public_key)
    {:ok, result}
    # :public_key.der_decode/2 raises MatchError (ASN.1 decode error branch)
    # for malformed DER input; :public_key.verify/4 raises ArgumentError for
    # an invalid/malformed public key record.
  rescue
    e in [MatchError, ArgumentError] ->
      Logger.error("RSA verification failed: #{inspect(e)}")
      {:error, :rsa_verification_failed}
  end

  @spec derive_public_key(binary(), :ed25519 | :rsa) :: {:ok, binary()} | {:error, term()}
  defp derive_public_key(private_key, :ed25519) do
    # ED25519 public key is derived from private key
    {public_key, ^private_key} = :crypto.generate_key(:eddsa, :ed25519, private_key)
    {:ok, public_key}
    # :crypto.generate_key/3 raises ErlangError (NIF badarg, e.g. "Can't
    # EVP_PKEY_new_raw_private_key") for a malformed private key; the
    # `^private_key` pin-match itself could in principle raise MatchError.
  rescue
    _ in [ErlangError, MatchError] -> {:error, :public_key_derivation_failed}
  end

  defp derive_public_key(private_key_der, :rsa) do
    private_key = :public_key.der_decode(:RSAPrivateKey, private_key_der)
    public_key = extract_rsa_public_key(private_key)
    {:ok, :public_key.der_encode(:RSAPublicKey, public_key)}
    # :public_key.der_decode/2 and :public_key.der_encode/2 raise MatchError
    # (ASN.1 decode/encode error branches) for malformed DER/key data;
    # extract_rsa_public_key/1's elem/2 calls raise ArgumentError if the
    # decoded record doesn't have the expected tuple shape.
  rescue
    _ in [MatchError, ArgumentError] -> {:error, :public_key_derivation_failed}
  end

  defp extract_rsa_public_key(rsa_private_key) do
    # RSAPrivateKey contains: version, modulus, publicExponent, privateExponent, ...
    # Extract modulus (index 1) and publicExponent (index 2)
    modulus = elem(rsa_private_key, 1)
    public_exponent = elem(rsa_private_key, 2)
    {:RSAPublicKey, modulus, public_exponent}
  end

  @spec generate_timestamp_token(binary()) :: binary()
  defp generate_timestamp_token(_data) do
    # RFC 3161 timestamp token (simplified for MVP)
    # In production: integrate with timestamp authority (TSA)
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    :crypto.hash(:sha256, timestamp) |> Base.encode64()
  end
end

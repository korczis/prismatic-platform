defmodule Prismatic.Crypto.SignerTest do
  @moduledoc """
  Comprehensive test suite for cryptographic signing functionality.

  Tests cover:
  - Key generation (ED25519 and RSA)
  - Signing operations
  - Signature verification
  - Encoding/decoding
  - Error handling
  - Security properties
  """

  use ExUnit.Case, async: true

  alias Prismatic.Crypto.Signer

  describe "generate_keypair/1 with ED25519" do
    test "generates valid ED25519 keypair" do
      assert {:ok, keypair} = Signer.generate_keypair()
      assert keypair.algorithm == :ed25519
      assert is_binary(keypair.public_key)
      assert is_binary(keypair.private_key)
      # ED25519 public key size
      assert byte_size(keypair.public_key) == 32
      # ED25519 private key size
      assert byte_size(keypair.private_key) == 32
      assert %DateTime{} = keypair.created_at
    end

    test "generates unique keypairs on each call" do
      {:ok, keypair1} = Signer.generate_keypair()
      {:ok, keypair2} = Signer.generate_keypair()

      assert keypair1.public_key != keypair2.public_key
      assert keypair1.private_key != keypair2.private_key
    end
  end

  describe "generate_keypair/1 with RSA" do
    test "generates valid RSA-2048 keypair" do
      assert {:ok, keypair} = Signer.generate_keypair(algorithm: :rsa)
      assert keypair.algorithm == :rsa
      assert is_binary(keypair.public_key)
      assert is_binary(keypair.private_key)
      # RSA keys are DER-encoded, so size varies
      assert byte_size(keypair.public_key) > 200
      assert byte_size(keypair.private_key) > 1000
      assert %DateTime{} = keypair.created_at
    end

    test "generates RSA-4096 keypair with option" do
      assert {:ok, keypair} = Signer.generate_keypair(algorithm: :rsa, rsa_bits: 4096)
      assert keypair.algorithm == :rsa
      # 4096-bit keys should be larger than 2048-bit
      assert byte_size(keypair.private_key) > 2000
    end

    test "rejects invalid RSA bit sizes" do
      assert {:error, {:invalid_rsa_bits, 1024}} =
               Signer.generate_keypair(algorithm: :rsa, rsa_bits: 1024)
    end
  end

  describe "sign/3 with ED25519" do
    setup do
      {:ok, keypair} = Signer.generate_keypair()
      %{keypair: keypair}
    end

    test "signs string data successfully", %{keypair: keypair} do
      data = "Important evidence data"

      assert {:ok, signature} = Signer.sign(data, keypair.private_key)
      assert signature.algorithm == :ed25519
      assert is_binary(signature.signature)
      # ED25519 signature size
      assert byte_size(signature.signature) == 64
      assert signature.public_key == keypair.public_key
      assert %DateTime{} = signature.signed_at
      assert signature.version == "1.0.0"
    end

    test "signs map data successfully", %{keypair: keypair} do
      data = %{
        case_id: "case-123",
        evidence: [%{id: "ev-1", type: :document}],
        timestamp: DateTime.utc_now()
      }

      assert {:ok, signature} = Signer.sign(data, keypair.private_key)
      assert signature.algorithm == :ed25519
      assert is_binary(signature.signature)
    end

    test "signs binary data successfully", %{keypair: keypair} do
      data = <<1, 2, 3, 4, 5>>

      assert {:ok, signature} = Signer.sign(data, keypair.private_key)
      assert signature.algorithm == :ed25519
      assert is_binary(signature.signature)
    end

    test "different data produces different signatures", %{keypair: keypair} do
      {:ok, sig1} = Signer.sign("data1", keypair.private_key)
      {:ok, sig2} = Signer.sign("data2", keypair.private_key)

      assert sig1.signature != sig2.signature
    end

    test "same data with same key produces deterministic signature", %{keypair: keypair} do
      data = "consistent data"

      {:ok, sig1} = Signer.sign(data, keypair.private_key)
      {:ok, sig2} = Signer.sign(data, keypair.private_key)

      # ED25519 signatures are deterministic
      assert sig1.signature == sig2.signature
    end
  end

  describe "sign/3 with RSA" do
    setup do
      {:ok, keypair} = Signer.generate_keypair(algorithm: :rsa)
      %{keypair: keypair}
    end

    test "signs data with RSA successfully", %{keypair: keypair} do
      data = "RSA signed data"

      assert {:ok, signature} = Signer.sign(data, keypair.private_key, algorithm: :rsa)
      assert signature.algorithm == :rsa
      assert is_binary(signature.signature)
      # RSA-2048 signature size
      assert byte_size(signature.signature) == 256
    end
  end

  describe "verify/3 with ED25519" do
    setup do
      {:ok, keypair} = Signer.generate_keypair()
      %{keypair: keypair}
    end

    test "verifies valid signature successfully", %{keypair: keypair} do
      data = "Authentic data"
      {:ok, signature} = Signer.sign(data, keypair.private_key)

      assert {:ok, :valid} = Signer.verify(data, signature, keypair.public_key)
    end

    test "verifies with public key from signature", %{keypair: keypair} do
      data = "Authentic data"
      {:ok, signature} = Signer.sign(data, keypair.private_key)

      # Should work without explicit public key
      assert {:ok, :valid} = Signer.verify(data, signature)
    end

    test "rejects tampered data", %{keypair: keypair} do
      original_data = "Original data"
      tampered_data = "Tampered data"

      {:ok, signature} = Signer.sign(original_data, keypair.private_key)

      assert {:error, :invalid_signature} =
               Signer.verify(tampered_data, signature, keypair.public_key)
    end

    test "rejects signature with wrong public key", %{keypair: keypair} do
      data = "Some data"
      {:ok, signature} = Signer.sign(data, keypair.private_key)

      # Generate different keypair
      {:ok, wrong_keypair} = Signer.generate_keypair()

      assert {:error, :invalid_signature} =
               Signer.verify(data, signature, wrong_keypair.public_key)
    end

    test "rejects forged signature", %{keypair: keypair} do
      data = "Data to forge"
      forged_signature = :crypto.strong_rand_bytes(64)

      fake_sig = %{
        algorithm: :ed25519,
        signature: forged_signature,
        public_key: keypair.public_key,
        signed_at: DateTime.utc_now(),
        version: "1.0.0"
      }

      assert {:error, :invalid_signature} = Signer.verify(data, fake_sig, keypair.public_key)
    end
  end

  describe "verify/3 with RSA" do
    setup do
      {:ok, keypair} = Signer.generate_keypair(algorithm: :rsa)
      %{keypair: keypair}
    end

    test "verifies RSA signature successfully", %{keypair: keypair} do
      data = "RSA signed data"
      {:ok, signature} = Signer.sign(data, keypair.private_key, algorithm: :rsa)

      assert {:ok, :valid} = Signer.verify(data, signature, keypair.public_key)
    end

    test "rejects tampered RSA signed data", %{keypair: keypair} do
      original = "Original RSA data"
      tampered = "Tampered RSA data"

      {:ok, signature} = Signer.sign(original, keypair.private_key, algorithm: :rsa)

      assert {:error, :invalid_signature} = Signer.verify(tampered, signature, keypair.public_key)
    end
  end

  describe "encode_signature/1 and decode_signature/1" do
    setup do
      {:ok, keypair} = Signer.generate_keypair()
      data = "Data to encode"
      {:ok, signature} = Signer.sign(data, keypair.private_key)
      %{signature: signature, data: data, keypair: keypair}
    end

    test "encodes signature to base64 string", %{signature: signature} do
      encoded = Signer.encode_signature(signature)

      assert is_binary(encoded)
      assert String.match?(encoded, ~r/^[A-Za-z0-9+\/=]+$/)
    end

    test "decodes encoded signature correctly", %{signature: signature} do
      encoded = Signer.encode_signature(signature)

      assert {:ok, decoded} = Signer.decode_signature(encoded)
      assert decoded.algorithm == signature.algorithm
      assert decoded.signature == signature.signature
      assert decoded.public_key == signature.public_key
      assert decoded.version == signature.version
    end

    test "encode-decode round-trip preserves signature", %{
      signature: signature,
      data: data,
      keypair: keypair
    } do
      encoded = Signer.encode_signature(signature)
      {:ok, decoded} = Signer.decode_signature(encoded)

      # Decoded signature should still verify
      assert {:ok, :valid} = Signer.verify(data, decoded, keypair.public_key)
    end

    test "rejects invalid base64 encoding" do
      invalid_encoded = "not-valid-base64!!!"

      assert {:error, :invalid_encoding} = Signer.decode_signature(invalid_encoded)
    end

    test "rejects malformed signature structure" do
      # Valid base64 but invalid JSON
      invalid = Base.encode64("not json")

      assert {:error, _} = Signer.decode_signature(invalid)
    end
  end

  describe "security properties" do
    test "private keys from different keypairs are different" do
      {:ok, kp1} = Signer.generate_keypair()
      {:ok, kp2} = Signer.generate_keypair()

      assert kp1.private_key != kp2.private_key
    end

    test "cannot derive private key from signature" do
      {:ok, keypair} = Signer.generate_keypair()
      data = "Secret data"
      {:ok, signature} = Signer.sign(data, keypair.private_key)

      # Signature should contain public key but not private key
      assert signature.public_key == keypair.public_key
      refute Map.has_key?(signature, :private_key)
    end

    test "signature verification requires correct public key" do
      {:ok, kp1} = Signer.generate_keypair()
      {:ok, kp2} = Signer.generate_keypair()

      data = "Data signed by kp1"
      {:ok, signature} = Signer.sign(data, kp1.private_key)

      # Should verify with correct public key
      assert {:ok, :valid} = Signer.verify(data, signature, kp1.public_key)

      # Should fail with wrong public key
      assert {:error, :invalid_signature} = Signer.verify(data, signature, kp2.public_key)
    end

    test "ED25519 signatures are compact (64 bytes)" do
      {:ok, keypair} = Signer.generate_keypair()
      {:ok, signature} = Signer.sign("test", keypair.private_key)

      assert byte_size(signature.signature) == 64
    end

    test "RSA-2048 signatures are 256 bytes" do
      {:ok, keypair} = Signer.generate_keypair(algorithm: :rsa)
      {:ok, signature} = Signer.sign("test", keypair.private_key, algorithm: :rsa)

      assert byte_size(signature.signature) == 256
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "ED25519 signing is fast" do
      {:ok, keypair} = Signer.generate_keypair()
      # 10KB data
      data = String.duplicate("x", 10_000)

      start = System.monotonic_time(:millisecond)
      {:ok, _signature} = Signer.sign(data, keypair.private_key)
      duration = System.monotonic_time(:millisecond) - start

      # ED25519 should sign 10KB in < 10ms
      assert duration < 10
    end

    @tag :performance
    test "ED25519 verification is fast" do
      {:ok, keypair} = Signer.generate_keypair()
      data = String.duplicate("x", 10_000)
      {:ok, signature} = Signer.sign(data, keypair.private_key)

      start = System.monotonic_time(:millisecond)
      {:ok, :valid} = Signer.verify(data, signature, keypair.public_key)
      duration = System.monotonic_time(:millisecond) - start

      # ED25519 should verify 10KB in < 10ms
      assert duration < 10
    end

    @tag :performance
    test "can sign many operations per second" do
      {:ok, keypair} = Signer.generate_keypair()
      data = "test data"
      iterations = 100

      start = System.monotonic_time(:millisecond)

      for _i <- 1..iterations do
        {:ok, _sig} = Signer.sign(data, keypair.private_key)
      end

      duration = System.monotonic_time(:millisecond) - start

      # Should complete 100 signatures in < 100ms (1000+ ops/sec)
      assert duration < 100
    end
  end

  describe "manifest signing integration" do
    test "signs manifest-like data structure" do
      {:ok, keypair} = Signer.generate_keypair()

      manifest = %{
        case_id: "inv-123",
        case_title: "Investigation Alpha",
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        evidence: [
          %{id: "ev-1", type: :document, sha256: "abc123"},
          %{id: "ev-2", type: :photo, sha256: "def456"}
        ],
        metadata: %{
          total_evidence: 2,
          case_status: :active,
          consent_verified: true
        }
      }

      assert {:ok, signature} = Signer.sign(manifest, keypair.private_key)
      assert {:ok, :valid} = Signer.verify(manifest, signature, keypair.public_key)

      # Encode for storage
      encoded = Signer.encode_signature(signature)
      assert is_binary(encoded)

      # Decode and verify
      {:ok, decoded} = Signer.decode_signature(encoded)
      assert {:ok, :valid} = Signer.verify(manifest, decoded, keypair.public_key)
    end

    test "detects tampered manifest" do
      {:ok, keypair} = Signer.generate_keypair()

      original_manifest = %{
        case_id: "inv-123",
        evidence: [%{id: "ev-1", amount: 1000}]
      }

      tampered_manifest = %{
        case_id: "inv-123",
        # Tampered amount
        evidence: [%{id: "ev-1", amount: 9999}]
      }

      {:ok, signature} = Signer.sign(original_manifest, keypair.private_key)

      # Original should verify
      assert {:ok, :valid} = Signer.verify(original_manifest, signature, keypair.public_key)

      # Tampered should fail
      assert {:error, :invalid_signature} =
               Signer.verify(tampered_manifest, signature, keypair.public_key)
    end
  end

  describe "error handling" do
    test "handles invalid private key gracefully" do
      invalid_key = <<0, 0, 0, 0>>
      data = "test"

      assert {:error, _} = Signer.sign(data, invalid_key)
    end

    test "handles invalid public key in verification gracefully" do
      {:ok, keypair} = Signer.generate_keypair()
      data = "test"
      {:ok, signature} = Signer.sign(data, keypair.private_key)

      invalid_public_key = <<0, 0, 0, 0>>

      assert {:error, _} = Signer.verify(data, signature, invalid_public_key)
    end

    test "handles corrupted signature data" do
      {:ok, keypair} = Signer.generate_keypair()
      data = "test"

      corrupted_sig = %{
        algorithm: :ed25519,
        # Invalid signature
        signature: <<0, 0, 0, 0>>,
        public_key: keypair.public_key,
        signed_at: DateTime.utc_now(),
        version: "1.0.0"
      }

      assert {:error, :invalid_signature} = Signer.verify(data, corrupted_sig, keypair.public_key)
    end
  end
end

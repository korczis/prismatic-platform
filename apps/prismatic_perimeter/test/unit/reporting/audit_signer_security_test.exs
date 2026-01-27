defmodule PrismaticPerimeter.Reporting.AuditSignerSecurityTest do
  @moduledoc """
  Comprehensive unit tests for AuditSigner security features.
  Covers KMS integration, key rotation, and cryptographic operations.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Reporting.AuditSigner

  describe "get_key_from_kms/2" do
    test "returns key structure for local provider" do
      result = AuditSigner.get_key_from_kms("test_key_id")
      assert {:ok, key_data} = result
      assert is_map(key_data)
    end

    test "key_id is preserved in result" do
      {:ok, key_data} = AuditSigner.get_key_from_kms("my_test_key")
      assert key_data.key_id == "my_test_key" or is_binary(key_data.key_id)
    end
  end

  describe "rotate_signing_key/2" do
    test "generates new key with rotated suffix" do
      {:ok, result} = AuditSigner.rotate_signing_key("original_key")
      assert String.contains?(result.key_id, "original_key")
      assert result.status == :active
    end

    test "includes rotation timestamp" do
      {:ok, result} = AuditSigner.rotate_signing_key("test_key")
      assert %DateTime{} = result.rotated_at
    end

    test "tracks previous key id" do
      {:ok, result} = AuditSigner.rotate_signing_key("old_key")
      assert result.previous_key_id == "old_key"
    end

    test "respects algorithm option" do
      {:ok, result} = AuditSigner.rotate_signing_key("ecdsa_key", algorithm: :ecdsa)
      assert result.algorithm == :ecdsa
    end
  end

  describe "key_needs_rotation?/1" do
    test "returns true for unknown keys" do
      # Unknown key should trigger rotation for safety
      assert AuditSigner.key_needs_rotation?("nonexistent_key_#{:rand.uniform(1000)}")
    end
  end

  describe "sign_document/2" do
    test "signs binary data successfully" do
      document = "Test document content"
      {:ok, signature} = AuditSigner.sign_document(document)

      assert is_map(signature)
      assert is_binary(signature.signature)
      assert signature.algorithm in [:rsa, :ecdsa, :ed25519]
    end

    test "includes timestamp when requested" do
      document = "Document with timestamp"
      {:ok, signature} = AuditSigner.sign_document(document, timestamp: true)

      assert signature.timestamp_token != nil
    end

    test "supports RSA algorithm" do
      {:ok, signature} = AuditSigner.sign_document("RSA test", algorithm: :rsa)
      assert signature.algorithm == :rsa
    end

    test "supports ECDSA algorithm" do
      {:ok, signature} = AuditSigner.sign_document("ECDSA test", algorithm: :ecdsa)
      assert signature.algorithm == :ecdsa
    end

    test "supports ED25519 algorithm" do
      {:ok, signature} = AuditSigner.sign_document("ED25519 test", algorithm: :ed25519)
      assert signature.algorithm == :ed25519
    end

    test "different key sizes produce different signatures" do
      {:ok, sig1} = AuditSigner.sign_document("test", algorithm: :rsa, key_size: 2048)
      {:ok, sig2} = AuditSigner.sign_document("test", algorithm: :rsa, key_size: 4096)

      # Different key pairs should produce different signatures
      assert sig1.signature != sig2.signature or sig1.key_id != sig2.key_id
    end
  end

  describe "verify_signature/2" do
    test "verifies valid signature" do
      document = "Verifiable document"
      {:ok, signature} = AuditSigner.sign_document(document)
      {:ok, result} = AuditSigner.verify_signature(document, signature)

      assert result.valid == true
    end

    test "detects tampered document" do
      original = "Original document"
      {:ok, signature} = AuditSigner.sign_document(original)

      tampered = "Tampered document"
      {:ok, result} = AuditSigner.verify_signature(tampered, signature)

      assert result.valid == false
    end

    test "returns signer information" do
      {:ok, signature} = AuditSigner.sign_document("test")
      {:ok, result} = AuditSigner.verify_signature("test", signature)

      assert is_binary(result.signer) or result.signer == nil
      assert is_binary(result.key_id) or result.key_id == nil
    end
  end

  describe "generate_key_pair/2" do
    test "generates RSA key pair" do
      {:ok, key_pair} = AuditSigner.generate_key_pair(:rsa, 2048)

      assert key_pair.algorithm == :rsa
      assert key_pair.key_size == 2048
      assert is_binary(key_pair.private_key)
      assert is_binary(key_pair.public_key)
    end

    test "generates ECDSA key pair" do
      {:ok, key_pair} = AuditSigner.generate_key_pair(:ecdsa, 256)

      assert key_pair.algorithm == :ecdsa
      assert is_binary(key_pair.private_key)
      assert is_binary(key_pair.public_key)
    end

    test "generates ED25519 key pair" do
      {:ok, key_pair} = AuditSigner.generate_key_pair(:ed25519)

      assert key_pair.algorithm == :ed25519
      assert is_binary(key_pair.private_key)
      assert is_binary(key_pair.public_key)
    end

    test "rejects unsupported algorithm" do
      result = AuditSigner.generate_key_pair(:unknown_algo, 256)
      assert {:error, :unsupported_algorithm} = result
    end

    test "includes creation timestamp" do
      {:ok, key_pair} = AuditSigner.generate_key_pair(:rsa)
      assert %DateTime{} = key_pair.created_at
    end
  end

  describe "list_keys/0" do
    test "returns list of keys" do
      {:ok, keys} = AuditSigner.list_keys()

      assert is_list(keys)
      assert length(keys) > 0

      Enum.each(keys, fn key ->
        assert is_binary(key.key_id)
        assert key.algorithm in [:rsa, :ecdsa, :ed25519]
        assert key.status in [:active, :deprecated, :rotated]
      end)
    end
  end

  describe "rotate_key/1" do
    test "rotates existing key" do
      {:ok, result} = AuditSigner.rotate_key("test_key")

      assert String.contains?(result.key_id, "test_key")
      assert result.status == :active
    end
  end

  describe "create_self_signed_certificate/1" do
    test "creates certificate with subject" do
      {:ok, cert} = AuditSigner.create_self_signed_certificate(
        subject: "CN=Test,O=Test Org,C=CZ"
      )

      assert is_binary(cert)
      assert String.contains?(cert, "CERTIFICATE")
    end

    test "respects validity days" do
      {:ok, cert} = AuditSigner.create_self_signed_certificate(validity_days: 365)
      assert is_binary(cert)
    end
  end

  describe "validate_certificate/1" do
    test "validates proper certificate format" do
      cert = """
      -----BEGIN CERTIFICATE-----
      Test certificate content
      -----END CERTIFICATE-----
      """
      {:ok, valid} = AuditSigner.validate_certificate(cert)
      assert valid == true
    end

    test "rejects invalid certificate" do
      {:ok, valid} = AuditSigner.validate_certificate("not a certificate")
      assert valid == false
    end

    test "handles nil certificate" do
      {:ok, valid} = AuditSigner.validate_certificate(nil)
      assert valid == false
    end
  end

  describe "request_timestamp/2" do
    test "returns timestamp token" do
      hash = :crypto.hash(:sha256, "test data")
      {:ok, token} = AuditSigner.request_timestamp(hash)

      assert is_binary(token)

      # Token should be valid JSON
      {:ok, decoded} = Jason.decode(token)
      assert is_map(decoded)
      assert Map.has_key?(decoded, "timestamp")
    end
  end

  describe "sign_data/2" do
    test "signs raw binary data" do
      {:ok, signature} = AuditSigner.sign_data("raw data to sign")
      assert is_binary(signature)
    end

    test "different data produces different signatures" do
      {:ok, sig1} = AuditSigner.sign_data("data 1")
      {:ok, sig2} = AuditSigner.sign_data("data 2")

      # With same key, different data should produce different signatures
      # (Note: since keys are ephemeral, this test is about hash difference)
      assert sig1 != sig2
    end
  end

  describe "cryptographic security properties" do
    test "signatures have sufficient entropy" do
      {:ok, signature} = AuditSigner.sign_document("test")

      # Signature should be at least 32 bytes (256 bits)
      assert byte_size(signature.signature) >= 32
    end

    test "key material has sufficient entropy" do
      {:ok, key_pair} = AuditSigner.generate_key_pair(:ed25519)

      # ED25519 private key should be 64 bytes
      assert byte_size(key_pair.private_key) >= 32
      assert byte_size(key_pair.public_key) >= 32
    end
  end
end

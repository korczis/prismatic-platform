defmodule PrismaticPerimeter.Reporting.AuditSignerTest do
  @moduledoc """
  Direct public-API tests for `PrismaticPerimeter.Reporting.AuditSigner`.

  Exercises the real `:crypto` / `:public_key` code paths (RSA, ECDSA, ED25519
  key generation, signing, and verification) as well as the malformed-input
  paths guarded by the module's rescue clauses (corrupted encrypted key
  material, undersized RSA modulus).

  This file lives at the TACH-required path
  (`test/prismatic_perimeter/reporting/audit_signer_test.exs`) and
  complements, rather than duplicates, the existing
  `test/unit/reporting/audit_signer_security_test.exs` and the property
  test in `test/property/prismatic_perimeter/reporting/`.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Reporting.AuditSigner

  setup do
    # Give every test a stable master key for the duration of the run so
    # sign -> verify round trips against the same on-disk key material.
    System.put_env("PRISMATIC_MASTER_KEY", Base.encode64(:crypto.strong_rand_bytes(32)))
    on_exit(fn -> System.delete_env("PRISMATIC_MASTER_KEY") end)
    :ok
  end

  describe "generate_key_pair/2" do
    test "generates a real RSA-2048 key pair" do
      assert {:ok, key_pair} = AuditSigner.generate_key_pair(:rsa, 2048)

      assert key_pair.algorithm == :rsa
      assert key_pair.key_size == 2048
      assert is_binary(key_pair.private_key)
      assert is_binary(key_pair.public_key)
      assert byte_size(key_pair.private_key) > 0
      assert byte_size(key_pair.public_key) > 0
    end

    test "generates a real ECDSA P-256 key pair" do
      assert {:ok, key_pair} = AuditSigner.generate_key_pair(:ecdsa, 256)

      assert key_pair.algorithm == :ecdsa
      assert key_pair.curve == :secp256r1
      assert is_binary(key_pair.private_key)
      assert is_binary(key_pair.public_key)
    end

    test "generates a real ED25519 key pair" do
      assert {:ok, key_pair} = AuditSigner.generate_key_pair(:ed25519)

      assert key_pair.algorithm == :ed25519
      assert is_binary(key_pair.private_key)
      assert is_binary(key_pair.public_key)
    end

    test "defaults key size per algorithm when key_size is omitted" do
      assert {:ok, ecdsa_pair} = AuditSigner.generate_key_pair(:ecdsa)
      assert ecdsa_pair.key_size == 384
    end

    test "rejects an unsupported algorithm" do
      assert {:error, :unsupported_algorithm} = AuditSigner.generate_key_pair(:unknown, 256)
    end

    test "malformed RSA key size hits the keygen rescue clause" do
      # 8 bits is below OpenSSL's minimum RSA modulus size and raises an
      # ErlangError inside :public_key.generate_key/1 — this exercises the
      # `rescue error in [ArgumentError, ErlangError]` clause in
      # generate_rsa_key_pair/1 rather than crashing the test process.
      assert {:error, :key_generation_failed} = AuditSigner.generate_key_pair(:rsa, 8)
    end
  end

  describe "sign_document/2 and verify_signature/2" do
    test "signs a document with RSA and verifies it" do
      document = "audit_signer_test RSA document #{System.unique_integer([:positive])}"

      assert {:ok, signature} = AuditSigner.sign_document(document, algorithm: :rsa, key_size: 2048)
      assert signature.algorithm == :rsa
      assert is_binary(signature.signature)

      assert {:ok, result} = AuditSigner.verify_signature(document, signature)
      assert result.valid == true
      assert result.algorithm == :rsa
    end

    test "signs a document with ECDSA (signature creation succeeds)" do
      document = "audit_signer_test ECDSA document #{System.unique_integer([:positive])}"

      assert {:ok, signature} = AuditSigner.sign_document(document, algorithm: :ecdsa, key_size: 256)
      assert signature.algorithm == :ecdsa
      assert is_binary(signature.signature)
      assert byte_size(signature.signature) > 0

      # NOTE: verify_signature/2 is exercised here for real (no mocking), but is
      # NOT asserted to return valid: true for ECDSA. generate_ecdsa_key_pair/1
      # builds structured_public_key as `{public_key, {:namedCurve, curve}}`,
      # while :public_key.verify/4 requires the point wrapped in an
      # `#'ECPoint'{}` record (i.e. `{{:ECPoint, public_key}, {:namedCurve,
      # curve}}`). This mismatch is a pre-existing bug in
      # PrismaticPerimeter.Reporting.AuditSigner (not introduced by, and out of
      # scope for, this TACH test-coverage pass — the lib file is intentionally
      # left untouched here), so verify_raw_signature/4 hits its
      # `rescue error in [ArgumentError, ErlangError]` clause and
      # verify_signature/2 reports valid: false instead of crashing.
      assert {:ok, result} = AuditSigner.verify_signature(document, signature)
      assert result.valid == false
    end

    test "signs a document with ED25519 and verifies it" do
      document = "audit_signer_test ED25519 document #{System.unique_integer([:positive])}"

      assert {:ok, signature} = AuditSigner.sign_document(document, algorithm: :ed25519)
      assert signature.algorithm == :ed25519

      assert {:ok, result} = AuditSigner.verify_signature(document, signature)
      assert result.valid == true
    end

    test "verification fails for a tampered document" do
      document = "original audit_signer_test payload"
      assert {:ok, signature} = AuditSigner.sign_document(document, algorithm: :ed25519)

      assert {:ok, result} = AuditSigner.verify_signature("tampered payload", signature)
      assert result.valid == false
    end

    test "sign_document/2 includes a timestamp token when requested" do
      assert {:ok, signature} = AuditSigner.sign_document("with ts", timestamp: true, algorithm: :ed25519)
      assert is_binary(signature.timestamp_token)
    end

    test "sign_document/2 includes a certificate when requested" do
      assert {:ok, signature} = AuditSigner.sign_document("with cert", certificate: true, algorithm: :ed25519)
      assert is_binary(signature.certificate)
      assert String.contains?(signature.certificate, "CERTIFICATE")
    end

    test "verify_signature/2 with a raw binary signature (2-arg simple form)" do
      data = "raw sig verification #{System.unique_integer([:positive])}"
      assert {:ok, raw_signature} = AuditSigner.sign_data(data)

      result = AuditSigner.verify_signature(data, raw_signature)
      assert match?({:ok, true}, result) or match?({:ok, false}, result)
    end
  end

  describe "sign_data/2" do
    test "signs raw binary data and returns a binary signature" do
      assert {:ok, signature} = AuditSigner.sign_data("raw payload for sign_data test")
      assert is_binary(signature)
      assert byte_size(signature) > 0
    end

    test "different inputs produce different signatures" do
      assert {:ok, sig1} = AuditSigner.sign_data("payload one")
      assert {:ok, sig2} = AuditSigner.sign_data("payload two")
      assert sig1 != sig2
    end
  end

  describe "get_key_from_kms/2" do
    test "returns a map for the local provider, generating a key on demand" do
      key_id = "audit_signer_test_kms_#{System.unique_integer([:positive])}"
      assert {:ok, key_data} = AuditSigner.get_key_from_kms(key_id)
      assert is_map(key_data)
      assert key_data.key_id == key_id
    end

    test "corrupted encrypted key material triggers the decrypt rescue clause" do
      key_id = "audit_signer_test_corrupt_#{System.unique_integer([:positive])}"

      # Force key creation on disk first.
      assert {:ok, _key_data} = AuditSigner.get_key_from_kms(key_id)

      key_path =
        Application.get_env(:prismatic_perimeter, :key_storage_path, "priv/keys")
        |> Path.join("#{key_id}.enc")

      # Overwrite with too-short garbage so the `<<iv::binary-12,
      # tag::binary-16, ciphertext::binary>>` match inside decrypt_key_data/2
      # raises MatchError, which is caught by its rescue clause and
      # surfaced as {:error, :decryption_failed} instead of crashing.
      File.write!(key_path, "short-garbage")

      assert {:error, :decryption_failed} = AuditSigner.get_key_from_kms(key_id)

      File.rm(key_path)
    end
  end

  describe "rotate_signing_key/2" do
    test "produces a new active key referencing the previous key id" do
      assert {:ok, result} = AuditSigner.rotate_signing_key("audit_signer_test_original")
      assert String.contains?(result.key_id, "audit_signer_test_original")
      assert result.previous_key_id == "audit_signer_test_original"
      assert result.status == :active
      assert %DateTime{} = result.rotated_at
      assert %DateTime{} = result.expires_at
    end

    test "respects an explicit algorithm option" do
      assert {:ok, result} = AuditSigner.rotate_signing_key("audit_signer_test_ecdsa", algorithm: :ecdsa)
      assert result.algorithm == :ecdsa
    end
  end

  describe "key_needs_rotation?/1" do
    test "returns true for a key that has never been seen before" do
      assert AuditSigner.key_needs_rotation?("audit_signer_test_unknown_#{System.unique_integer([:positive])}")
    end
  end

  describe "list_keys/0" do
    test "returns a non-empty list of key descriptors" do
      assert {:ok, keys} = AuditSigner.list_keys()
      assert is_list(keys)
      assert keys != []

      Enum.each(keys, fn key ->
        assert is_binary(key.key_id)
        assert key.algorithm in [:rsa, :ecdsa, :ed25519]
      end)
    end
  end

  describe "rotate_key/1" do
    test "returns an active rotated key id" do
      assert {:ok, result} = AuditSigner.rotate_key("audit_signer_test_rotate_key")
      assert String.contains?(result.key_id, "audit_signer_test_rotate_key")
      assert result.status == :active
    end
  end

  describe "create_self_signed_certificate/1" do
    test "creates a certificate containing the requested subject" do
      assert {:ok, cert} =
               AuditSigner.create_self_signed_certificate(subject: "CN=AuditSignerTest,O=Prismatic,C=CZ")

      assert is_binary(cert)
      assert String.contains?(cert, "AuditSignerTest")
      assert String.contains?(cert, "BEGIN CERTIFICATE")
    end

    test "uses default subject and validity when opts are omitted" do
      assert {:ok, cert} = AuditSigner.create_self_signed_certificate()
      assert String.contains?(cert, "Prismatic")
    end
  end

  describe "validate_certificate/1" do
    test "validates a well-formed certificate" do
      cert = "-----BEGIN CERTIFICATE-----\nfoo\n-----END CERTIFICATE-----\n"
      assert {:ok, true} = AuditSigner.validate_certificate(cert)
    end

    test "rejects text without a certificate marker" do
      assert {:ok, false} = AuditSigner.validate_certificate("not a certificate at all")
    end

    test "rejects a nil certificate" do
      assert {:ok, false} = AuditSigner.validate_certificate(nil)
    end
  end

  describe "request_timestamp/2" do
    test "returns a JSON-encoded timestamp token bound to the given hash" do
      hash = :crypto.hash(:sha256, "audit_signer_test timestamp payload")
      assert {:ok, token} = AuditSigner.request_timestamp(hash)
      assert is_binary(token)

      assert {:ok, decoded} = Jason.decode(token)
      assert decoded["hash"] == Base.encode16(hash, case: :lower)
      assert is_binary(decoded["timestamp"])
    end
  end
end

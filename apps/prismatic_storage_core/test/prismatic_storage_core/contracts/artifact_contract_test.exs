defmodule PrismaticStorageCore.Contracts.ArtifactContractTest do
  @moduledoc """
  Tests for Artifact Contract validation.

  Covers:
  - Required field validation
  - Type checking
  - Constraint enforcement
  - Content hash integrity verification
  - Normalization
  """
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Contracts.ArtifactContract

  @valid_artifact %{
    id: "artifact_12345",
    source_id: :dns_resolver,
    entity_ref: %{type: :domain, name: "example.com"},
    content_hash: nil,
    content_type: "text/plain",
    raw_data: "192.168.1.1",
    fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
    request_fingerprint: "fp_abc123def456gh"
  }

  setup do
    # Compute valid hash for test artifact
    hash = ArtifactContract.compute_hash("192.168.1.1")
    artifact = Map.put(@valid_artifact, :content_hash, hash)
    {:ok, artifact: artifact, hash: hash}
  end

  describe "validate/1" do
    test "accepts valid artifact", %{artifact: artifact} do
      assert :ok = ArtifactContract.validate(artifact)
    end

    test "rejects non-map input" do
      assert {:error, [{:invalid_input, _}]} = ArtifactContract.validate("not a map")
      assert {:error, [{:invalid_input, _}]} = ArtifactContract.validate(nil)
    end

    test "rejects artifact missing required fields" do
      {:error, errors} = ArtifactContract.validate(%{})

      required_fields = ArtifactContract.required_fields()
      assert length(errors) >= length(required_fields)

      for field <- required_fields do
        assert Enum.any?(errors, fn
                 {:missing_required, ^field} -> true
                 {:missing_required, field_str} -> to_string(field) == field_str
                 _ -> false
               end)
      end
    end

    test "rejects artifact with wrong types", %{artifact: artifact} do
      bad_artifact = %{artifact | source_id: "should_be_atom"}
      {:error, errors} = ArtifactContract.validate(bad_artifact)

      assert Enum.any?(errors, fn
               {:type_mismatch, msg} -> String.contains?(msg, "source_id")
               _ -> false
             end)
    end

    test "rejects invalid id format", %{artifact: artifact} do
      bad_artifact = %{artifact | id: "invalid_format"}
      {:error, errors} = ArtifactContract.validate(bad_artifact)

      assert Enum.any?(errors, fn
               {:constraint_violation, msg} -> String.contains?(msg, "id")
               _ -> false
             end)
    end

    test "rejects invalid content_hash format", %{artifact: artifact} do
      bad_artifact = %{artifact | content_hash: "too_short"}
      {:error, errors} = ArtifactContract.validate(bad_artifact)

      assert Enum.any?(errors, fn
               {:constraint_violation, msg} -> String.contains?(msg, "content_hash")
               _ -> false
             end)
    end

    test "rejects hash/content mismatch", %{artifact: artifact} do
      bad_artifact = %{artifact | content_hash: String.duplicate("a", 64)}
      {:error, errors} = ArtifactContract.validate(bad_artifact)

      assert Enum.any?(errors, fn
               {:integrity_error, _} -> true
               _ -> false
             end)
    end
  end

  describe "validate_and_normalize/1" do
    test "returns normalized artifact with defaults", %{artifact: artifact} do
      {:ok, normalized} = ArtifactContract.validate_and_normalize(artifact)

      assert normalized.metadata == %{}
      assert normalized.url == nil
      assert normalized.ttl_seconds == nil
    end

    test "preserves explicit values", %{artifact: artifact} do
      artifact_with_metadata =
        Map.merge(artifact, %{
          metadata: %{custom: "value"},
          url: "https://example.com",
          ttl_seconds: 3600
        })

      {:ok, normalized} = ArtifactContract.validate_and_normalize(artifact_with_metadata)

      assert normalized.metadata == %{custom: "value"}
      assert normalized.url == "https://example.com"
      assert normalized.ttl_seconds == 3600
    end
  end

  describe "verify_integrity/1" do
    test "returns true for matching hash", %{artifact: artifact} do
      assert ArtifactContract.verify_integrity(artifact)
    end

    test "returns false for mismatched hash", %{artifact: artifact} do
      bad_artifact = %{artifact | content_hash: String.duplicate("b", 64)}
      refute ArtifactContract.verify_integrity(bad_artifact)
    end

    test "returns false for invalid input" do
      refute ArtifactContract.verify_integrity(%{})
      refute ArtifactContract.verify_integrity(nil)
    end
  end

  describe "compute_hash/1" do
    test "returns 64-character lowercase hex string" do
      hash = ArtifactContract.compute_hash("test data")

      assert is_binary(hash)
      assert String.length(hash) == 64
      assert Regex.match?(~r/^[a-f0-9]{64}$/, hash)
    end

    test "same input produces same hash" do
      hash1 = ArtifactContract.compute_hash("test data")
      hash2 = ArtifactContract.compute_hash("test data")

      assert hash1 == hash2
    end

    test "different input produces different hash" do
      hash1 = ArtifactContract.compute_hash("test data 1")
      hash2 = ArtifactContract.compute_hash("test data 2")

      refute hash1 == hash2
    end
  end

  describe "compute_request_fingerprint/3" do
    test "returns 16-character string" do
      fingerprint =
        ArtifactContract.compute_request_fingerprint(
          :dns_resolver,
          %{type: :domain, name: "example.com"},
          []
        )

      assert is_binary(fingerprint)
      assert String.length(fingerprint) == 16
    end

    test "same input produces same fingerprint" do
      entity = %{type: :domain, name: "example.com"}

      fp1 = ArtifactContract.compute_request_fingerprint(:dns, entity, [])
      fp2 = ArtifactContract.compute_request_fingerprint(:dns, entity, [])

      assert fp1 == fp2
    end

    test "different inputs produce different fingerprints" do
      entity1 = %{type: :domain, name: "example.com"}
      entity2 = %{type: :domain, name: "other.com"}

      fp1 = ArtifactContract.compute_request_fingerprint(:dns, entity1, [])
      fp2 = ArtifactContract.compute_request_fingerprint(:dns, entity2, [])

      refute fp1 == fp2
    end
  end

  describe "metadata accessors" do
    test "required_fields returns list of atoms" do
      fields = ArtifactContract.required_fields()

      assert is_list(fields)
      assert Enum.all?(fields, &is_atom/1)
      assert :id in fields
      assert :source_id in fields
      assert :raw_data in fields
    end

    test "type_specs returns map" do
      specs = ArtifactContract.type_specs()

      assert is_map(specs)
      assert Map.has_key?(specs, :id)
      assert specs.id == :string
    end

    test "constraints returns map" do
      constraints = ArtifactContract.constraints()

      assert is_map(constraints)
      assert Map.has_key?(constraints, :id)
      assert Map.has_key?(constraints.id, :pattern)
    end
  end
end

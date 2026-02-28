defmodule PrismaticStorageCore.Contracts.AssertionContractTest do
  @moduledoc """
  Tests for Assertion Contract validation.

  Covers:
  - Required field validation
  - Type checking
  - Constraint enforcement
  - Conflict detection
  - Confidence calculations
  - Grouping operations
  """
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Contracts.AssertionContract

  @valid_assertion %{
    id: "assertion_12345",
    claim: :domain_resolves_to_ip,
    subject: %{type: :domain, name: "example.com"},
    value: "192.168.1.1",
    source_id: :dns_resolver,
    artifact_hash: String.duplicate("a", 64),
    confidence: 0.95,
    created_at: DateTime.utc_now() |> DateTime.truncate(:second)
  }

  describe "validate/1" do
    test "accepts valid assertion" do
      assert :ok = AssertionContract.validate(@valid_assertion)
    end

    test "rejects non-map input" do
      assert {:error, [{:invalid_input, _}]} = AssertionContract.validate("not a map")
      assert {:error, [{:invalid_input, _}]} = AssertionContract.validate(nil)
    end

    test "rejects assertion missing required fields" do
      {:error, errors} = AssertionContract.validate(%{})

      required_fields = AssertionContract.required_fields()
      assert length(errors) >= length(required_fields)

      for field <- required_fields do
        assert Enum.any?(errors, fn
                 {:missing_required, ^field} -> true
                 {:missing_required, field_str} -> to_string(field) == field_str
                 _ -> false
               end)
      end
    end

    test "rejects assertion with wrong types" do
      bad_assertion = %{@valid_assertion | source_id: "should_be_atom"}
      {:error, errors} = AssertionContract.validate(bad_assertion)

      assert Enum.any?(errors, fn
               {:type_mismatch, msg} -> String.contains?(msg, "source_id")
               _ -> false
             end)
    end

    test "rejects invalid id format" do
      bad_assertion = %{@valid_assertion | id: "invalid_format"}
      {:error, errors} = AssertionContract.validate(bad_assertion)

      assert Enum.any?(errors, fn
               {:constraint_violation, msg} -> String.contains?(msg, "id")
               _ -> false
             end)
    end

    test "rejects invalid artifact_hash format" do
      bad_assertion = %{@valid_assertion | artifact_hash: "too_short"}
      {:error, errors} = AssertionContract.validate(bad_assertion)

      assert Enum.any?(errors, fn
               {:constraint_violation, msg} -> String.contains?(msg, "artifact_hash")
               _ -> false
             end)
    end

    test "rejects confidence out of range" do
      too_low = %{@valid_assertion | confidence: -0.1}
      {:error, errors1} = AssertionContract.validate(too_low)

      assert Enum.any?(errors1, fn {:constraint_violation, msg} ->
               String.contains?(msg, "confidence")
             end)

      too_high = %{@valid_assertion | confidence: 1.5}
      {:error, errors2} = AssertionContract.validate(too_high)

      assert Enum.any?(errors2, fn {:constraint_violation, msg} ->
               String.contains?(msg, "confidence")
             end)
    end

    test "accepts confidence at boundaries" do
      assert :ok = AssertionContract.validate(%{@valid_assertion | confidence: 0.0})
      assert :ok = AssertionContract.validate(%{@valid_assertion | confidence: 1.0})
    end

    test "accepts any value type" do
      assert :ok = AssertionContract.validate(%{@valid_assertion | value: "string"})
      assert :ok = AssertionContract.validate(%{@valid_assertion | value: 123})
      assert :ok = AssertionContract.validate(%{@valid_assertion | value: %{nested: "map"}})
      assert :ok = AssertionContract.validate(%{@valid_assertion | value: [1, 2, 3]})
      assert :ok = AssertionContract.validate(%{@valid_assertion | value: true})
    end
  end

  describe "validate_and_normalize/1" do
    test "returns normalized assertion with defaults" do
      {:ok, normalized} = AssertionContract.validate_and_normalize(@valid_assertion)

      assert normalized.metadata == %{}
      assert normalized.extraction_path == nil
    end

    test "preserves explicit values" do
      assertion_with_extras =
        Map.merge(@valid_assertion, %{
          metadata: %{custom: "value"},
          extraction_path: "json.path.to.value"
        })

      {:ok, normalized} = AssertionContract.validate_and_normalize(assertion_with_extras)

      assert normalized.metadata == %{custom: "value"}
      assert normalized.extraction_path == "json.path.to.value"
    end
  end

  describe "conflicts?/2" do
    test "detects conflict: same claim, same subject, different values" do
      a1 = @valid_assertion
      a2 = %{@valid_assertion | value: "192.168.1.2", id: "assertion_67890"}

      assert AssertionContract.conflicts?(a1, a2)
    end

    test "no conflict: same claim, same subject, same value" do
      a1 = @valid_assertion
      a2 = %{@valid_assertion | id: "assertion_67890"}

      refute AssertionContract.conflicts?(a1, a2)
    end

    test "no conflict: different claims" do
      a1 = @valid_assertion

      a2 = %{
        @valid_assertion
        | claim: :domain_has_mx,
          id: "assertion_67890",
          value: "mx.example.com"
      }

      refute AssertionContract.conflicts?(a1, a2)
    end

    test "no conflict: different subjects" do
      a1 = @valid_assertion

      a2 = %{
        @valid_assertion
        | subject: %{type: :domain, name: "other.com"},
          id: "assertion_67890"
      }

      refute AssertionContract.conflicts?(a1, a2)
    end
  end

  describe "detect_conflicts/1" do
    test "finds all conflicts in list" do
      a1 = @valid_assertion
      a2 = %{@valid_assertion | value: "192.168.1.2", id: "assertion_2"}
      a3 = %{@valid_assertion | value: "192.168.1.3", id: "assertion_3"}
      a4 = %{@valid_assertion | claim: :domain_has_mx, id: "assertion_4", value: "mx.example.com"}

      conflicts = AssertionContract.detect_conflicts([a1, a2, a3, a4])

      # a1 conflicts with a2 and a3; a2 conflicts with a3
      # Total: 3 conflicts
      assert length(conflicts) == 3
    end

    test "returns empty list when no conflicts" do
      a1 = @valid_assertion
      a2 = %{@valid_assertion | claim: :domain_has_mx, id: "assertion_2", value: "mx.example.com"}

      assert [] = AssertionContract.detect_conflicts([a1, a2])
    end

    test "handles empty list" do
      assert [] = AssertionContract.detect_conflicts([])
    end

    test "handles single assertion" do
      assert [] = AssertionContract.detect_conflicts([@valid_assertion])
    end
  end

  describe "authoritative?/1" do
    test "returns true for confidence >= 0.8" do
      assert AssertionContract.authoritative?(%{confidence: 0.8})
      assert AssertionContract.authoritative?(%{confidence: 0.95})
      assert AssertionContract.authoritative?(%{confidence: 1.0})
    end

    test "returns false for confidence < 0.8" do
      refute AssertionContract.authoritative?(%{confidence: 0.79})
      refute AssertionContract.authoritative?(%{confidence: 0.5})
      refute AssertionContract.authoritative?(%{confidence: 0.0})
    end
  end

  describe "group_by_claim/1" do
    test "groups assertions by claim type" do
      a1 = %{@valid_assertion | claim: :domain_resolves_to_ip}
      a2 = %{@valid_assertion | claim: :domain_has_mx, id: "assertion_2"}
      a3 = %{@valid_assertion | claim: :domain_resolves_to_ip, id: "assertion_3"}

      groups = AssertionContract.group_by_claim([a1, a2, a3])

      assert map_size(groups) == 2
      assert length(groups[:domain_resolves_to_ip]) == 2
      assert length(groups[:domain_has_mx]) == 1
    end

    test "handles empty list" do
      assert %{} = AssertionContract.group_by_claim([])
    end
  end

  describe "group_by_subject/1" do
    test "groups assertions by subject" do
      subject1 = %{type: :domain, name: "example.com"}
      subject2 = %{type: :domain, name: "other.com"}

      a1 = %{@valid_assertion | subject: subject1}
      a2 = %{@valid_assertion | subject: subject2, id: "assertion_2"}
      a3 = %{@valid_assertion | subject: subject1, id: "assertion_3"}

      groups = AssertionContract.group_by_subject([a1, a2, a3])

      assert map_size(groups) == 2
      assert length(groups[subject1]) == 2
      assert length(groups[subject2]) == 1
    end
  end

  describe "combined_confidence/1" do
    test "returns 0.0 for empty list" do
      assert AssertionContract.combined_confidence([]) == 0.0
    end

    test "returns single confidence for single assertion" do
      assert 0.95 = AssertionContract.combined_confidence([%{confidence: 0.95}])
    end

    test "combines confidences using corroboration formula" do
      # Two sources with 0.5 each: 1 - (0.5 * 0.5) = 0.75
      combined =
        AssertionContract.combined_confidence([
          %{confidence: 0.5},
          %{confidence: 0.5}
        ])

      assert_in_delta combined, 0.75, 0.001
    end

    test "caps at 1.0" do
      combined =
        AssertionContract.combined_confidence([
          %{confidence: 0.9},
          %{confidence: 0.9},
          %{confidence: 0.9}
        ])

      assert combined <= 1.0
    end
  end

  describe "metadata accessors" do
    test "required_fields returns list of atoms" do
      fields = AssertionContract.required_fields()

      assert is_list(fields)
      assert Enum.all?(fields, &is_atom/1)
      assert :id in fields
      assert :claim in fields
      assert :confidence in fields
    end

    test "type_specs returns map" do
      specs = AssertionContract.type_specs()

      assert is_map(specs)
      assert Map.has_key?(specs, :id)
      assert specs.id == :string
    end

    test "constraints returns map" do
      constraints = AssertionContract.constraints()

      assert is_map(constraints)
      assert Map.has_key?(constraints, :id)
      assert Map.has_key?(constraints.id, :pattern)
    end

    test "known_claims returns list of atoms" do
      claims = AssertionContract.known_claims()

      assert is_list(claims)
      assert Enum.all?(claims, &is_atom/1)
      assert :domain_resolves_to_ip in claims
      assert :company_exists_in_registry in claims
    end
  end
end

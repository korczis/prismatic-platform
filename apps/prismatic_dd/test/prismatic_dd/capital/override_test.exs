defmodule PrismaticDd.Capital.OverrideTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.Override

  @valid_attrs %{
    case_id: "case-001",
    inputs_hash: "abc123def456",
    author: "analyst@example.com",
    field: :recommendation,
    original_value: :proceed,
    override_value: :proceed_with_conditions,
    justification: "Additional risk factors identified in secondary review requiring conditions."
  }

  # ── new/1 ────────────────────────────────────────────────────────────

  describe "new/1" do
    test "creates override with valid attrs" do
      assert {:ok, %Override{} = override} = Override.new(@valid_attrs)
      assert override.case_id == "case-001"
      assert override.inputs_hash == "abc123def456"
      assert override.author == "analyst@example.com"
      assert override.field == :recommendation
      assert override.original_value == :proceed
      assert override.override_value == :proceed_with_conditions
      assert override.justification == @valid_attrs.justification
      assert is_binary(override.id)
      assert %DateTime{} = override.created_at
    end

    test "generates unique IDs on each call" do
      {:ok, o1} = Override.new(@valid_attrs)
      {:ok, o2} = Override.new(@valid_attrs)
      {:ok, o3} = Override.new(@valid_attrs)
      ids = [o1.id, o2.id, o3.id]
      assert length(Enum.uniq(ids)) == 3
    end

    test "generated ID is a non-empty string" do
      {:ok, override} = Override.new(@valid_attrs)
      assert is_binary(override.id)
      assert byte_size(override.id) > 0
    end

    test "created_at is truncated to seconds" do
      {:ok, override} = Override.new(@valid_attrs)
      assert override.created_at.microsecond == {0, 0}
    end

    test "accepts all overridable fields" do
      for field <- Override.overridable_fields() do
        attrs = %{@valid_attrs | field: field}
        assert {:ok, %Override{field: ^field}} = Override.new(attrs)
      end
    end

    test "rejects non-overridable field :case_id" do
      attrs = %{@valid_attrs | field: :case_id}
      assert {:error, msg} = Override.new(attrs)
      assert msg =~ "not overridable"
    end

    test "rejects non-overridable field :inputs_hash" do
      attrs = %{@valid_attrs | field: :inputs_hash}
      assert {:error, msg} = Override.new(attrs)
      assert msg =~ "not overridable"
    end

    test "rejects non-overridable field :generated_at" do
      attrs = %{@valid_attrs | field: :generated_at}
      assert {:error, msg} = Override.new(attrs)
      assert msg =~ "not overridable"
    end

    test "rejects missing field key" do
      attrs = Map.delete(@valid_attrs, :field)
      assert {:error, "Field is required"} = Override.new(attrs)
    end

    test "rejects short justification (under 10 chars)" do
      attrs = %{@valid_attrs | justification: "Too short"}
      assert {:error, msg} = Override.new(attrs)
      assert msg =~ "at least 10 characters"
    end

    test "accepts justification exactly 10 characters" do
      attrs = %{@valid_attrs | justification: "1234567890"}
      assert {:ok, %Override{}} = Override.new(attrs)
    end

    test "rejects 9-char justification" do
      attrs = %{@valid_attrs | justification: "123456789"}
      assert {:error, msg} = Override.new(attrs)
      assert msg =~ "at least 10 characters"
    end

    test "rejects missing justification key" do
      attrs = Map.delete(@valid_attrs, :justification)
      assert {:error, "Justification is required"} = Override.new(attrs)
    end

    test "rejects missing author key" do
      attrs = Map.delete(@valid_attrs, :author)
      assert {:error, "Author is required"} = Override.new(attrs)
    end

    test "rejects empty string author" do
      attrs = %{@valid_attrs | author: ""}
      assert {:error, "Author is required"} = Override.new(attrs)
    end

    test "accepts single-char author" do
      attrs = %{@valid_attrs | author: "A"}
      assert {:ok, %Override{author: "A"}} = Override.new(attrs)
    end

    test "override_value can be an integer (score override)" do
      attrs = %{@valid_attrs | field: :structural_fragility_score, original_value: 45, override_value: 80}
      assert {:ok, %Override{override_value: 80}} = Override.new(attrs)
    end

    test "override_value can be a list (red_flags override)" do
      flags = [%{name: "New Flag", severity: :high, evidence_refs: ["manual review"]}]
      attrs = %{@valid_attrs | field: :red_flags, original_value: [], override_value: flags}
      assert {:ok, %Override{override_value: ^flags}} = Override.new(attrs)
    end

    test "override_value can be a list (scenarios override)" do
      scenarios = [%{type: :conservative, title: "New", probability_hint: "Custom", bullets: ["X"]}]
      attrs = %{@valid_attrs | field: :scenarios, original_value: [], override_value: scenarios}
      assert {:ok, %Override{override_value: ^scenarios}} = Override.new(attrs)
    end

    test "raises KeyError when required map keys are missing from attrs" do
      assert_raise KeyError, fn ->
        Override.new(%{field: :recommendation, justification: "Long enough justification", author: "test"})
      end
    end

    test "validation checks happen in order: field, justification, author" do
      # Missing field AND short justification AND missing author:
      # field is checked first
      attrs = Map.delete(@valid_attrs, :field) |> Map.put(:justification, "X") |> Map.delete(:author)
      assert {:error, "Field is required"} = Override.new(attrs)
    end
  end

  # ── to_map/1 ─────────────────────────────────────────────────────────

  describe "to_map/1" do
    test "serializes all fields" do
      {:ok, override} = Override.new(@valid_attrs)
      map = Override.to_map(override)

      assert map.id == override.id
      assert map.case_id == "case-001"
      assert map.inputs_hash == "abc123def456"
      assert map.author == "analyst@example.com"
      assert map.field == "recommendation"
      assert map.justification == @valid_attrs.justification
      assert is_binary(map.created_at)
    end

    test "serializes atom field to string" do
      {:ok, override} = Override.new(@valid_attrs)
      map = Override.to_map(override)
      assert map.field == "recommendation"
    end

    test "serializes atom original_value to string" do
      {:ok, override} = Override.new(@valid_attrs)
      map = Override.to_map(override)
      assert map.original_value == "proceed"
    end

    test "serializes atom override_value to string" do
      {:ok, override} = Override.new(@valid_attrs)
      map = Override.to_map(override)
      assert map.override_value == "proceed_with_conditions"
    end

    test "preserves non-atom values as-is for integer" do
      attrs = %{@valid_attrs | field: :structural_fragility_score, original_value: 45, override_value: 80}
      {:ok, override} = Override.new(attrs)
      map = Override.to_map(override)
      assert map.original_value == 45
      assert map.override_value == 80
    end

    test "preserves list values as-is for red_flags" do
      flags = [%{name: "Flag", severity: :high, evidence_refs: []}]
      attrs = %{@valid_attrs | field: :red_flags, original_value: [], override_value: flags}
      {:ok, override} = Override.new(attrs)
      map = Override.to_map(override)
      assert map.override_value == flags
    end

    test "created_at is serialized as ISO 8601 string" do
      {:ok, override} = Override.new(@valid_attrs)
      map = Override.to_map(override)
      assert {:ok, _, _} = DateTime.from_iso8601(map.created_at)
    end
  end

  # ── from_map/1 ───────────────────────────────────────────────────────

  describe "from_map/1" do
    test "deserializes from atom-keyed map" do
      {:ok, override} = Override.new(@valid_attrs)
      map = Override.to_map(override)
      restored = Override.from_map(map)

      assert restored.id == override.id
      assert restored.case_id == override.case_id
      assert restored.inputs_hash == override.inputs_hash
      assert restored.author == override.author
      assert restored.field == override.field
      assert restored.justification == override.justification
    end

    test "deserializes from string-keyed map" do
      map = %{
        "id" => "test-id-123",
        "case_id" => "case-002",
        "inputs_hash" => "xyz",
        "author" => "reviewer@example.com",
        "field" => "recommendation",
        "original_value" => "proceed",
        "override_value" => "halt",
        "justification" => "Critical risk discovered during review process.",
        "created_at" => "2026-02-16T22:00:00Z"
      }

      override = Override.from_map(map)
      assert override.id == "test-id-123"
      assert override.case_id == "case-002"
      assert override.field == :recommendation
      assert override.override_value == :halt
      assert override.original_value == "proceed"
    end

    test "deserializes recommendation override_value to atom" do
      map = %{
        "id" => "id",
        "case_id" => "c",
        "inputs_hash" => "h",
        "author" => "a",
        "field" => "recommendation",
        "original_value" => "proceed",
        "override_value" => "proceed_with_conditions",
        "justification" => "j",
        "created_at" => "2026-01-01T00:00:00Z"
      }

      override = Override.from_map(map)
      assert override.override_value == :proceed_with_conditions
    end

    test "non-recommendation fields keep override_value as-is" do
      map = %{
        "id" => "id",
        "case_id" => "c",
        "inputs_hash" => "h",
        "author" => "a",
        "field" => "structural_fragility_score",
        "original_value" => 45,
        "override_value" => 80,
        "justification" => "j",
        "created_at" => "2026-01-01T00:00:00Z"
      }

      override = Override.from_map(map)
      assert override.override_value == 80
    end

    test "parses created_at from ISO 8601 string" do
      map = %{
        "id" => "id",
        "case_id" => "c",
        "inputs_hash" => "h",
        "author" => "a",
        "field" => "recommendation",
        "original_value" => "proceed",
        "override_value" => "halt",
        "justification" => "j",
        "created_at" => "2026-03-15T14:30:00Z"
      }

      override = Override.from_map(map)
      assert override.created_at == ~U[2026-03-15 14:30:00Z]
    end

    test "passes through existing DateTime for created_at" do
      dt = ~U[2026-06-01 12:00:00Z]

      map = %{
        id: "id",
        case_id: "c",
        inputs_hash: "h",
        author: "a",
        field: "recommendation",
        original_value: "proceed",
        override_value: "halt",
        justification: "j",
        created_at: dt
      }

      override = Override.from_map(map)
      assert override.created_at == dt
    end

    test "handles invalid created_at string by falling back to utc_now" do
      map = %{
        "id" => "id",
        "case_id" => "c",
        "inputs_hash" => "h",
        "author" => "a",
        "field" => "recommendation",
        "original_value" => "proceed",
        "override_value" => "halt",
        "justification" => "j",
        "created_at" => "not-a-date"
      }

      override = Override.from_map(map)
      assert %DateTime{} = override.created_at
    end

    test "normalizes mixed atom and string keys" do
      map = %{
        :id => "id",
        "case_id" => "c",
        :inputs_hash => "h",
        "author" => "a",
        :field => "recommendation",
        "original_value" => "proceed",
        :override_value => "halt",
        "justification" => "j",
        :created_at => "2026-01-01T00:00:00Z"
      }

      override = Override.from_map(map)
      assert override.id == "id"
      assert override.case_id == "c"
      assert override.field == :recommendation
    end
  end

  # ── round-trip to_map -> from_map ────────────────────────────────────

  describe "serialization round-trip" do
    test "recommendation override survives round-trip" do
      {:ok, original} = Override.new(@valid_attrs)
      map = Override.to_map(original)
      restored = Override.from_map(map)

      assert restored.id == original.id
      assert restored.case_id == original.case_id
      assert restored.inputs_hash == original.inputs_hash
      assert restored.author == original.author
      assert restored.field == original.field
      assert restored.justification == original.justification
      assert restored.override_value == :proceed_with_conditions
    end

    test "score override survives round-trip" do
      attrs = %{@valid_attrs | field: :structural_fragility_score, original_value: 45, override_value: 80}
      {:ok, original} = Override.new(attrs)
      map = Override.to_map(original)
      restored = Override.from_map(map)

      assert restored.field == :structural_fragility_score
      assert restored.override_value == 80
      assert restored.original_value == 45
    end

    test "double round-trip produces stable results" do
      {:ok, original} = Override.new(@valid_attrs)
      map1 = Override.to_map(original)
      restored1 = Override.from_map(map1)
      map2 = Override.to_map(restored1)
      restored2 = Override.from_map(map2)

      assert restored1.id == restored2.id
      assert restored1.field == restored2.field
      assert restored1.override_value == restored2.override_value
    end
  end

  # ── overridable_fields/0 ────────────────────────────────────────────

  describe "overridable_fields/0" do
    test "returns exactly 5 fields" do
      fields = Override.overridable_fields()
      assert length(fields) == 5
    end

    test "contains all expected fields" do
      fields = Override.overridable_fields()
      assert :recommendation in fields
      assert :structural_fragility_score in fields
      assert :reputational_instability_score in fields
      assert :red_flags in fields
      assert :scenarios in fields
    end

    test "returns atoms not strings" do
      for field <- Override.overridable_fields() do
        assert is_atom(field)
      end
    end

    test "is deterministic" do
      assert Override.overridable_fields() == Override.overridable_fields()
    end
  end
end

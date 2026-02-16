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

  describe "new/1" do
    test "creates override with valid attrs" do
      assert {:ok, %Override{} = override} = Override.new(@valid_attrs)
      assert override.case_id == "case-001"
      assert override.inputs_hash == "abc123def456"
      assert override.author == "analyst@example.com"
      assert override.field == :recommendation
      assert override.original_value == :proceed
      assert override.override_value == :proceed_with_conditions
      assert is_binary(override.id)
      assert %DateTime{} = override.created_at
    end

    test "generates unique IDs" do
      {:ok, o1} = Override.new(@valid_attrs)
      {:ok, o2} = Override.new(@valid_attrs)
      refute o1.id == o2.id
    end

    test "rejects non-overridable field" do
      attrs = %{@valid_attrs | field: :case_id}
      assert {:error, msg} = Override.new(attrs)
      assert msg =~ "not overridable"
    end

    test "rejects missing field" do
      attrs = Map.delete(@valid_attrs, :field)
      assert {:error, "Field is required"} = Override.new(attrs)
    end

    test "rejects short justification" do
      attrs = %{@valid_attrs | justification: "Too short"}
      assert {:error, msg} = Override.new(attrs)
      assert msg =~ "at least 10 characters"
    end

    test "rejects missing justification" do
      attrs = Map.delete(@valid_attrs, :justification)
      assert {:error, "Justification is required"} = Override.new(attrs)
    end

    test "rejects missing author" do
      attrs = Map.delete(@valid_attrs, :author)
      assert {:error, "Author is required"} = Override.new(attrs)
    end

    test "accepts all overridable fields" do
      for field <- Override.overridable_fields() do
        attrs = %{@valid_attrs | field: field}
        assert {:ok, %Override{field: ^field}} = Override.new(attrs)
      end
    end
  end

  describe "to_map/1 and from_map/1" do
    test "round-trips correctly" do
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

    test "serializes atoms to strings" do
      {:ok, override} = Override.new(@valid_attrs)
      map = Override.to_map(override)

      assert map.field == "recommendation"
      assert map.original_value == "proceed"
      assert map.override_value == "proceed_with_conditions"
      assert is_binary(map.created_at)
    end

    test "handles string keys in from_map" do
      map = %{
        "id" => "test-id",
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
      assert override.case_id == "case-002"
      assert override.field == :recommendation
      assert override.override_value == :halt
    end
  end

  describe "overridable_fields/0" do
    test "returns expected fields" do
      fields = Override.overridable_fields()
      assert :recommendation in fields
      assert :structural_fragility_score in fields
      assert :reputational_instability_score in fields
      assert :red_flags in fields
      assert :scenarios in fields
      assert length(fields) == 5
    end
  end
end

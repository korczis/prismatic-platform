defmodule PrismaticDd.Graph.RelationshipCoverageTest do
  @moduledoc """
  Additional Relationship tests for complete label/1 and inverse_type/1 coverage.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Graph.Relationship

  @all_types [
    :owns,
    :owned_by,
    :director_of,
    :has_director,
    :shareholder_of,
    :has_shareholder,
    :partner_with,
    :employee_of,
    :employs,
    :related_to,
    :invested_in,
    :has_investor,
    :founded,
    :founded_by,
    :family_of,
    :associated_with
  ]

  # ============================================================================
  # label/1 - all 16 types
  # ============================================================================

  describe "label/1 completeness" do
    test "all 16 relationship types have labels" do
      for type <- @all_types do
        label = Relationship.label(type)
        assert is_binary(label), "label/1 should return string for #{type}"
        assert String.length(label) > 0, "label for #{type} should not be empty"
      end
    end

    test "specific labels for types not in existing tests" do
      assert Relationship.label(:owned_by) == "owned by"
      assert Relationship.label(:has_director) == "has director"
      assert Relationship.label(:has_shareholder) == "has shareholder"
      assert Relationship.label(:employee_of) == "employee of"
      assert Relationship.label(:employs) == "employs"
      assert Relationship.label(:related_to) == "related to"
      assert Relationship.label(:invested_in) == "invested in"
      assert Relationship.label(:has_investor) == "has investor"
      assert Relationship.label(:founded) == "founded"
      assert Relationship.label(:founded_by) == "founded by"
      assert Relationship.label(:family_of) == "family of"
      assert Relationship.label(:associated_with) == "associated with"
    end
  end

  # ============================================================================
  # inverse_type/1 - double-inverse roundtrip
  # ============================================================================

  describe "inverse_type/1 completeness" do
    test "all 16 types have inverses" do
      for type <- @all_types do
        inverse = Relationship.inverse_type(type)
        assert is_atom(inverse), "inverse_type/1 should return atom for #{type}"
        assert inverse in @all_types, "inverse of #{type} (#{inverse}) should be a valid type"
      end
    end

    test "double inverse roundtrip returns original type" do
      for type <- @all_types do
        assert Relationship.inverse_type(Relationship.inverse_type(type)) == type,
               "double inverse of #{type} should return #{type}"
      end
    end

    test "missing inverse pairs from existing test" do
      assert Relationship.inverse_type(:has_shareholder) == :shareholder_of
      assert Relationship.inverse_type(:employs) == :employee_of
      assert Relationship.inverse_type(:has_investor) == :invested_in
      assert Relationship.inverse_type(:founded_by) == :founded
    end
  end

  # ============================================================================
  # from_map/1 edge cases
  # ============================================================================

  describe "from_map/1 edge cases" do
    test "handles string keys" do
      map = %{
        "id" => "rel-abc123",
        "from_id" => "person-1",
        "to_id" => "company-1",
        "type" => "director_of",
        "attributes" => %{"percentage" => 50},
        "metadata" => %{},
        "created_at" => "2025-01-01T00:00:00Z",
        "updated_at" => "2025-01-01T00:00:00Z"
      }

      rel = Relationship.from_map(map)
      assert rel.id == "rel-abc123"
      assert rel.from_id == "person-1"
      assert rel.type == :director_of
    end

    test "handles nil values gracefully" do
      map = %{
        "id" => "rel-nil-test",
        "from_id" => "a",
        "to_id" => "b",
        "type" => "owns",
        "attributes" => nil,
        "metadata" => nil,
        "created_at" => nil,
        "updated_at" => nil
      }

      rel = Relationship.from_map(map)
      assert rel.attributes == %{}
      assert rel.metadata == %{}
      assert rel.created_at == nil
      assert rel.updated_at == nil
    end

    test "handles atom keys" do
      map = %{
        id: "rel-atom",
        from_id: "x",
        to_id: "y",
        type: :employs,
        attributes: %{},
        metadata: %{},
        created_at: "2025-06-01T00:00:00Z",
        updated_at: "2025-06-01T00:00:00Z"
      }

      rel = Relationship.from_map(map)
      assert rel.id == "rel-atom"
      assert rel.from_id == "x"
      assert rel.to_id == "y"
      assert rel.type == :employs
    end
  end

  # ============================================================================
  # to_map/1 completeness
  # ============================================================================

  describe "to_map/1 for all types" do
    test "serializes type as string for all types" do
      for type <- @all_types do
        rel = Relationship.new("a", "b", type)
        map = Relationship.to_map(rel)

        assert map.type == Atom.to_string(type),
               "to_map should serialize #{type} as \"#{type}\""
      end
    end
  end
end

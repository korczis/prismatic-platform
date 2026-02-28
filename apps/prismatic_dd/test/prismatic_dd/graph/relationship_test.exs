defmodule PrismaticDd.Graph.RelationshipTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Graph.Relationship

  describe "new/4" do
    test "creates relationship with type" do
      rel = Relationship.new("person-1", "company-1", :director_of)

      assert rel.from_id == "person-1"
      assert rel.to_id == "company-1"
      assert rel.type == :director_of
      assert String.starts_with?(rel.id, "rel-")
      assert rel.created_at != nil
    end

    test "creates relationship with attributes" do
      rel = Relationship.new("person-1", "company-1", :shareholder_of, %{percentage: 25.0})

      assert rel.attributes.percentage == 25.0
    end
  end

  describe "convenience constructors" do
    test "owns/3 creates ownership relationship" do
      rel = Relationship.owns("person-1", "asset-1")

      assert rel.type == :owns
      assert rel.from_id == "person-1"
      assert rel.to_id == "asset-1"
    end

    test "director_of/3 creates directorship" do
      rel = Relationship.director_of("person-1", "company-1")

      assert rel.type == :director_of
    end

    test "shareholder_of/4 creates shareholding with percentage" do
      rel = Relationship.shareholder_of("person-1", "company-1", 33.5)

      assert rel.type == :shareholder_of
      assert rel.attributes.percentage == 33.5
    end

    test "partner_with/3 creates partnership" do
      rel = Relationship.partner_with("company-1", "company-2")

      assert rel.type == :partner_with
    end

    test "invested_in/3 creates investment" do
      rel = Relationship.invested_in("fund-1", "startup-1")

      assert rel.type == :invested_in
    end
  end

  describe "inverse_type/1" do
    test "returns correct inverse types" do
      assert Relationship.inverse_type(:owns) == :owned_by
      assert Relationship.inverse_type(:owned_by) == :owns
      assert Relationship.inverse_type(:director_of) == :has_director
      assert Relationship.inverse_type(:has_director) == :director_of
      assert Relationship.inverse_type(:shareholder_of) == :has_shareholder
      assert Relationship.inverse_type(:employee_of) == :employs
      assert Relationship.inverse_type(:invested_in) == :has_investor
      assert Relationship.inverse_type(:founded) == :founded_by
    end

    test "symmetric types return themselves" do
      assert Relationship.inverse_type(:partner_with) == :partner_with
      assert Relationship.inverse_type(:related_to) == :related_to
      assert Relationship.inverse_type(:family_of) == :family_of
      assert Relationship.inverse_type(:associated_with) == :associated_with
    end
  end

  describe "label/1" do
    test "returns human-readable labels" do
      assert Relationship.label(:owns) == "owns"
      assert Relationship.label(:director_of) == "director of"
      assert Relationship.label(:shareholder_of) == "shareholder of"
      assert Relationship.label(:partner_with) == "partner with"
    end
  end

  describe "serialization" do
    test "to_map/1 serializes relationship" do
      rel = Relationship.shareholder_of("person-1", "company-1", 50.0)
      map = Relationship.to_map(rel)

      assert map.id == rel.id
      assert map.from_id == "person-1"
      assert map.to_id == "company-1"
      assert map.type == "shareholder_of"
      assert map.attributes.percentage == 50.0
    end

    test "from_map/1 deserializes relationship" do
      original = Relationship.director_of("person-1", "company-1")
      map = Relationship.to_map(original)
      restored = Relationship.from_map(map)

      assert restored.id == original.id
      assert restored.type == :director_of
      assert restored.from_id == original.from_id
      assert restored.to_id == original.to_id
    end

    test "round-trip preserves all data" do
      rel =
        Relationship.shareholder_of("person-1", "company-1", 25.0, %{
          voting_rights: true,
          acquired: "2024-01-01"
        })

      restored = rel |> Relationship.to_map() |> Relationship.from_map()

      # Attributes keep their original key types through round-trip
      assert restored.attributes[:percentage] == 25.0 || restored.attributes["percentage"] == 25.0

      assert restored.attributes[:voting_rights] == true ||
               restored.attributes["voting_rights"] == true
    end
  end

  describe "ID generation" do
    test "same entities and type produce same ID" do
      rel1 = Relationship.new("a", "b", :owns)
      rel2 = Relationship.new("a", "b", :owns)

      assert rel1.id == rel2.id
    end

    test "different types produce different IDs" do
      rel1 = Relationship.new("a", "b", :owns)
      rel2 = Relationship.new("a", "b", :director_of)

      assert rel1.id != rel2.id
    end

    test "direction matters for ID" do
      rel1 = Relationship.new("a", "b", :owns)
      rel2 = Relationship.new("b", "a", :owns)

      assert rel1.id != rel2.id
    end
  end
end

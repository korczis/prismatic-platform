defmodule PrismaticDd.Graph.StoreTest do
  use ExUnit.Case

  alias PrismaticDd.Graph.Relationship
  alias PrismaticDd.Graph.Store

  setup do
    # Clean up before each test
    Enum.each(Store.list(), fn rel ->
      Store.delete(rel.id)
    end)

    :ok
  end

  describe "save/1 and get/1" do
    test "saves and retrieves relationship" do
      rel = Relationship.director_of("person-1", "company-1")
      {:ok, saved} = Store.save(rel)

      assert saved.id == rel.id

      {:ok, retrieved} = Store.get(rel.id)
      assert retrieved.type == :director_of
    end

    test "returns not_found for missing relationship" do
      assert {:error, :not_found} = Store.get("nonexistent")
    end
  end

  describe "list/0" do
    test "lists all relationships" do
      {:ok, _} = Store.save(Relationship.director_of("p1", "c1"))
      {:ok, _} = Store.save(Relationship.shareholder_of("p2", "c1", 50.0))

      rels = Store.list()
      assert length(rels) >= 2
    end

    test "does not crash sorting a relationship with created_at: nil, and trails it" do
      # Regression: Enum.sort_by(& &1.created_at, {:desc, DateTime}) raised
      # FunctionClauseError as soon as any relationship (e.g. legacy/
      # migrated data) had created_at: nil, since DateTime comparison
      # requires two actual DateTime structs.
      {:ok, timestamped} = Store.save(Relationship.director_of("p3", "c3"))
      legacy = %{Relationship.shareholder_of("p4", "c3", 10.0) | created_at: nil}
      {:ok, _} = Store.save(legacy)

      rels = Store.list()

      assert Enum.any?(rels, &(&1.id == timestamped.id))
      assert Enum.any?(rels, &(&1.id == legacy.id))

      # nil-created_at entries trail every timestamped entry.
      timestamped_index = Enum.find_index(rels, &(&1.id == timestamped.id))
      legacy_index = Enum.find_index(rels, &(&1.id == legacy.id))
      assert legacy_index > timestamped_index
    end
  end

  describe "from_entity/1" do
    test "gets relationships from entity" do
      {:ok, _} = Store.save(Relationship.director_of("person-a", "company-1"))
      {:ok, _} = Store.save(Relationship.shareholder_of("person-a", "company-2", 30.0))
      {:ok, _} = Store.save(Relationship.director_of("person-b", "company-1"))

      rels = Store.from_entity("person-a")
      assert length(rels) == 2
      assert Enum.all?(rels, &(&1.from_id == "person-a"))
    end

    test "returns empty for entity with no outgoing relationships" do
      rels = Store.from_entity("nonexistent-entity")
      assert rels == []
    end
  end

  describe "to_entity/1" do
    test "gets relationships to entity" do
      {:ok, _} = Store.save(Relationship.director_of("person-a", "target-company"))
      {:ok, _} = Store.save(Relationship.shareholder_of("person-b", "target-company", 25.0))
      {:ok, _} = Store.save(Relationship.director_of("person-a", "other-company"))

      rels = Store.to_entity("target-company")
      assert length(rels) == 2
      assert Enum.all?(rels, &(&1.to_id == "target-company"))
    end
  end

  describe "connected_to/1" do
    test "gets all relationships for entity" do
      {:ok, _} = Store.save(Relationship.director_of("center", "company-1"))
      {:ok, _} = Store.save(Relationship.owns("owner", "center"))

      rels = Store.connected_to("center")
      assert length(rels) == 2
    end

    test "deduplicates relationships" do
      rel = Relationship.partner_with("a", "b")
      {:ok, _} = Store.save(rel)

      # partner_with is symmetric, but stored once
      rels_a = Store.connected_to("a")
      rels_b = Store.connected_to("b")

      assert length(rels_a) == 1
      assert length(rels_b) == 1
    end
  end

  describe "delete/1" do
    test "deletes relationship and updates indexes" do
      rel = Relationship.director_of("person-x", "company-x")
      {:ok, _} = Store.save(rel)

      assert :ok = Store.delete(rel.id)
      assert {:error, :not_found} = Store.get(rel.id)
      assert Store.from_entity("person-x") == []
      assert Store.to_entity("company-x") == []
    end
  end

  describe "delete_for_entity/1" do
    test "deletes all relationships for entity" do
      {:ok, _} = Store.save(Relationship.director_of("target", "c1"))
      {:ok, _} = Store.save(Relationship.shareholder_of("target", "c2", 10.0))
      {:ok, _} = Store.save(Relationship.owns("owner", "target"))

      assert :ok = Store.delete_for_entity("target")
      assert Store.connected_to("target") == []
    end
  end

  describe "traverse/2" do
    setup do
      # Build a small graph:
      # A -> B -> C -> D
      # A -> E
      {:ok, _} = Store.save(Relationship.new("A", "B", :related_to))
      {:ok, _} = Store.save(Relationship.new("B", "C", :related_to))
      {:ok, _} = Store.save(Relationship.new("C", "D", :related_to))
      {:ok, _} = Store.save(Relationship.new("A", "E", :related_to))

      :ok
    end

    test "depth 0 returns only start entity" do
      result = Store.traverse("A", 0)
      assert result == %{"A" => 0}
    end

    test "depth 1 returns immediate neighbors" do
      result = Store.traverse("A", 1)

      assert Map.has_key?(result, "A")
      assert Map.has_key?(result, "B")
      assert Map.has_key?(result, "E")
      refute Map.has_key?(result, "C")
      refute Map.has_key?(result, "D")

      assert result["A"] == 0
      assert result["B"] == 1
      assert result["E"] == 1
    end

    test "depth 2 includes 2-hop neighbors" do
      result = Store.traverse("A", 2)

      assert result["A"] == 0
      assert result["B"] == 1
      assert result["E"] == 1
      assert result["C"] == 2
      refute Map.has_key?(result, "D")
    end

    test "depth 3 includes full graph" do
      result = Store.traverse("A", 3)

      assert result["D"] == 3
    end
  end

  describe "related_entities/2" do
    setup do
      {:ok, _} = Store.save(Relationship.new("center", "n1", :related_to))
      {:ok, _} = Store.save(Relationship.new("center", "n2", :related_to))
      {:ok, _} = Store.save(Relationship.new("n1", "n3", :related_to))

      :ok
    end

    test "returns related entity IDs excluding start" do
      result = Store.related_entities("center", 1)

      assert "n1" in result
      assert "n2" in result
      refute "center" in result
      refute "n3" in result
    end

    test "respects depth parameter" do
      result = Store.related_entities("center", 2)

      assert "n1" in result
      assert "n2" in result
      assert "n3" in result
    end
  end
end

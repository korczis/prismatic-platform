defmodule PrismaticNexus.Entity.StoreTest do
  use ExUnit.Case

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Store

  setup do
    # Clear the store before each test
    Store.clear()
    :ok
  end

  defp make_entity(type \\ :company, name \\ "Test Corp", identifiers \\ %{id: "unique"}) do
    {:ok, entity} = Canonical.new(type, name, identifiers)
    entity
  end

  describe "put/1 and get/1" do
    test "stores and retrieves an entity" do
      entity = make_entity()
      assert :ok = Store.put(entity)
      assert {:ok, retrieved} = Store.get(entity.id)
      assert retrieved.id == entity.id
      assert retrieved.canonical_name == entity.canonical_name
    end

    test "overwrites entity with same ID" do
      entity1 = make_entity(:company, "Test Corp", %{id: "same"})

      {:ok, entity2} =
        Canonical.new(:company, "Test Corp", %{id: "same"}, attributes: %{updated: true})

      Store.put(entity1)
      Store.put(entity2)

      {:ok, retrieved} = Store.get(entity1.id)
      assert retrieved.attributes == %{updated: true}
    end

    test "returns error for non-existent entity" do
      assert {:error, :not_found} = Store.get("nonexistent_id")
    end
  end

  describe "exists?/1" do
    test "returns true for existing entity" do
      entity = make_entity()
      Store.put(entity)
      assert Store.exists?(entity.id)
    end

    test "returns false for non-existent entity" do
      refute Store.exists?("nonexistent_id")
    end
  end

  describe "delete/1" do
    test "removes an entity" do
      entity = make_entity()
      Store.put(entity)
      assert Store.exists?(entity.id)

      Store.delete(entity.id)
      refute Store.exists?(entity.id)
    end

    test "deleting non-existent entity does not error" do
      assert :ok = Store.delete("nonexistent_id")
    end
  end

  describe "list_by_type/1" do
    test "returns entities of specified type" do
      company = make_entity(:company, "Corp", %{id: "c1"})
      person = make_entity(:person, "Jan", %{id: "p1"})
      Store.put(company)
      Store.put(person)

      companies = Store.list_by_type(:company)
      assert length(companies) == 1
      assert hd(companies).type == :company

      persons = Store.list_by_type(:person)
      assert length(persons) == 1
      assert hd(persons).type == :person
    end

    test "returns empty list for type with no entities" do
      assert Store.list_by_type(:domain) == []
    end

    test "returns multiple entities of same type" do
      Store.put(make_entity(:company, "Corp A", %{id: "a"}))
      Store.put(make_entity(:company, "Corp B", %{id: "b"}))
      Store.put(make_entity(:company, "Corp C", %{id: "c"}))

      companies = Store.list_by_type(:company)
      assert length(companies) == 3
    end
  end

  describe "count/0" do
    test "returns 0 for empty store" do
      assert Store.count() == 0
    end

    test "returns correct count after insertions" do
      Store.put(make_entity(:company, "A", %{id: "1"}))
      Store.put(make_entity(:company, "B", %{id: "2"}))
      Store.put(make_entity(:person, "C", %{id: "3"}))

      assert Store.count() == 3
    end

    test "does not count deleted entities" do
      entity = make_entity()
      Store.put(entity)
      assert Store.count() == 1

      Store.delete(entity.id)
      assert Store.count() == 0
    end
  end

  describe "stats/0" do
    test "returns initial stats" do
      stats = Store.stats()
      assert stats.puts == 0
      assert stats.gets == 0
      assert stats.deletes == 0
    end

    test "tracks put operations" do
      Store.put(make_entity(:company, "A", %{id: "1"}))
      Store.put(make_entity(:company, "B", %{id: "2"}))

      stats = Store.stats()
      assert stats.puts == 2
    end

    test "tracks delete operations" do
      entity = make_entity()
      Store.put(entity)
      Store.delete(entity.id)

      stats = Store.stats()
      assert stats.deletes == 1
    end
  end

  describe "clear/0" do
    test "removes all entities" do
      Store.put(make_entity(:company, "A", %{id: "1"}))
      Store.put(make_entity(:company, "B", %{id: "2"}))
      assert Store.count() == 2

      Store.clear()
      assert Store.count() == 0
    end

    test "resets stats" do
      Store.put(make_entity())
      Store.clear()

      stats = Store.stats()
      assert stats.puts == 0
      assert stats.deletes == 0
    end
  end
end

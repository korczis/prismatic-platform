defmodule PrismaticDd.Entity.StoreTest do
  use ExUnit.Case

  alias PrismaticDd.Entity
  alias PrismaticDd.Entity.Store

  setup do
    # Clean up before each test
    Enum.each(Store.list(), fn entity ->
      Store.delete(entity.id)
    end)

    :ok
  end

  describe "save/1 and get/1" do
    test "saves and retrieves entity" do
      entity = Entity.person("Test Person")
      {:ok, saved} = Store.save(entity)

      assert saved.id == entity.id
      assert saved.updated_at != nil

      {:ok, retrieved} = Store.get(entity.id)
      assert retrieved.name == "Test Person"
    end

    test "returns not_found for missing entity" do
      assert {:error, :not_found} = Store.get("nonexistent-id")
    end

    test "updates existing entity" do
      entity = Entity.person("Original Name")
      {:ok, _} = Store.save(entity)

      updated = %{entity | name: "Updated Name"}
      {:ok, saved} = Store.save(updated)

      assert saved.name == "Updated Name"
      {:ok, retrieved} = Store.get(entity.id)
      assert retrieved.name == "Updated Name"
    end
  end

  describe "list/1" do
    test "lists all entities" do
      {:ok, _} = Store.save(Entity.person("Person 1"))
      {:ok, _} = Store.save(Entity.company("Company 1"))

      entities = Store.list()
      assert length(entities) >= 2
    end

    test "filters by type" do
      {:ok, _} = Store.save(Entity.person("Person A"))
      {:ok, _} = Store.save(Entity.company("Company A"))

      persons = Store.list(:person)
      assert Enum.all?(persons, &(&1.type == :person))

      companies = Store.list(:company)
      assert Enum.all?(companies, &(&1.type == :company))
    end

    test "returns list of entities" do
      {:ok, _} = Store.save(Entity.person("First"))
      {:ok, _} = Store.save(Entity.person("Second"))

      entities = Store.list()
      assert length(entities) >= 2
      names = Enum.map(entities, & &1.name)
      assert "First" in names
      assert "Second" in names
    end
  end

  describe "delete/1" do
    test "deletes existing entity" do
      entity = Entity.person("To Delete")
      {:ok, _} = Store.save(entity)

      assert :ok = Store.delete(entity.id)
      assert {:error, :not_found} = Store.get(entity.id)
    end

    test "returns not_found for missing entity" do
      assert {:error, :not_found} = Store.delete("nonexistent")
    end
  end

  describe "search/1" do
    test "finds entities by partial name match" do
      {:ok, _} = Store.save(Entity.person("John Smith"))
      {:ok, _} = Store.save(Entity.person("Jane Smith"))
      {:ok, _} = Store.save(Entity.company("Smith Corp"))

      results = Store.search("Smith")
      assert length(results) >= 3
    end

    test "case-insensitive search" do
      {:ok, _} = Store.save(Entity.person("UPPERCASE"))

      results = Store.search("uppercase")
      assert length(results) >= 1
    end

    test "returns empty for no matches" do
      results = Store.search("zzzznonexistentzzzz")
      assert results == []
    end
  end

  describe "find_by_identifier/2" do
    test "finds entity by identifier" do
      entity =
        Entity.company("Test Company")
        |> Entity.add_identifier("ico", "12345678")

      {:ok, _} = Store.save(entity)

      results = Store.find_by_identifier("ico", "12345678")
      assert length(results) >= 1
      assert Enum.any?(results, &(&1.id == entity.id))
    end

    test "returns empty for no matches" do
      results = Store.find_by_identifier("ico", "00000000")
      assert results == []
    end
  end

  describe "PubSub broadcasts" do
    test "broadcasts :entity_saved on save" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:entities")
      entity = Entity.person("PubSub Broadcast Test")
      {:ok, saved} = Store.save(entity)

      assert_receive {:entity_saved, ^saved}, 1000
    end

    test "broadcasts :entity_deleted on delete" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:entities")
      entity = Entity.person("PubSub Delete Test")
      {:ok, _saved} = Store.save(entity)

      # Consume the save broadcast
      assert_receive {:entity_saved, _}, 1000

      :ok = Store.delete(entity.id)
      assert_receive {:entity_deleted, id}, 1000
      assert id == entity.id
    end
  end
end

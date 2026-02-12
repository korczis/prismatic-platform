defmodule PrismaticWeb.Contexts.CzechLegalCacheTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Contexts.CzechLegalCache
  alias PrismaticWeb.CzechLegal.Schema.CachedEntity

  # doctest disabled: source doctests have compilation errors (bare function calls)
  # doctest CzechLegalCache

  describe "create_cached_entity/1" do
    test "creates entity with valid attributes" do
      attrs = %{
        cache_key: "company:12345678",
        entity_id: "12345678",
        entity_type: "company",
        data: %{ares_data: %{ico: "12345678", company_name: "Test s.r.o."}}
      }

      assert {:ok, entity} = CzechLegalCache.create_cached_entity(attrs)
      assert entity.cache_key == "company:12345678"
      assert entity.entity_id == "12345678"
      assert entity.entity_type == "company"
      assert entity.priority == "cold"
      assert entity.access_count == 0
    end

    test "returns error with invalid attributes" do
      attrs = %{cache_key: "", data: %{}}

      assert {:error, changeset} = CzechLegalCache.create_cached_entity(attrs)
      refute changeset.valid?
    end

    test "enforces unique cache_key constraint" do
      attrs = %{
        cache_key: "company:12345678",
        data: %{test: "data"}
      }

      assert {:ok, _entity1} = CzechLegalCache.create_cached_entity(attrs)
      assert {:error, changeset} = CzechLegalCache.create_cached_entity(attrs)
      assert %{cache_key: ["has already been taken"]} = errors_on(changeset)
    end
  end

  describe "upsert_cached_entity/1" do
    test "inserts new entity" do
      attrs = %{
        cache_key: "company:11111111",
        data: %{version: 1}
      }

      assert {:ok, entity} = CzechLegalCache.upsert_cached_entity(attrs)
      assert entity.data == %{"version" => 1}
    end

    test "updates existing entity on conflict" do
      attrs = %{
        cache_key: "company:22222222",
        data: %{version: 1}
      }

      assert {:ok, entity1} = CzechLegalCache.upsert_cached_entity(attrs)
      assert entity1.data == %{"version" => 1}

      # Upsert with same cache_key
      updated_attrs = %{
        cache_key: "company:22222222",
        data: %{version: 2, updated: true}
      }

      assert {:ok, entity2} = CzechLegalCache.upsert_cached_entity(updated_attrs)
      assert entity2.id == entity1.id
      assert entity2.data == %{"version" => 2, "updated" => true}
    end
  end

  describe "get_cached_entity/1" do
    test "returns entity by id" do
      {:ok, entity} = create_test_entity()

      assert fetched = CzechLegalCache.get_cached_entity(entity.id)
      assert fetched.id == entity.id
      assert fetched.cache_key == entity.cache_key
    end

    test "returns nil for non-existent id" do
      assert CzechLegalCache.get_cached_entity(Ecto.UUID.generate()) == nil
    end
  end

  describe "get_by_cache_key/2" do
    test "returns entity by cache_key" do
      {:ok, entity} = create_test_entity(cache_key: "test:find_by_key")

      assert fetched = CzechLegalCache.get_by_cache_key("test:find_by_key")
      assert fetched.cache_key == "test:find_by_key"
    end

    test "tracks access by default" do
      {:ok, entity} = create_test_entity(cache_key: "test:track_access")

      assert fetched = CzechLegalCache.get_by_cache_key("test:track_access")
      assert fetched.access_count == 1
      assert fetched.last_accessed

      # Fetch again
      assert fetched2 = CzechLegalCache.get_by_cache_key("test:track_access")
      assert fetched2.access_count == 2
    end

    test "skips access tracking when requested" do
      {:ok, entity} = create_test_entity(cache_key: "test:no_track")

      assert fetched = CzechLegalCache.get_by_cache_key("test:no_track", false)
      assert fetched.access_count == 0
      assert fetched.last_accessed == nil
    end

    test "returns nil for non-existent cache_key" do
      assert CzechLegalCache.get_by_cache_key("nonexistent:key") == nil
    end
  end

  describe "get_by_entity/3" do
    test "returns entity by entity_id and type" do
      {:ok, entity} =
        create_test_entity(
          entity_id: "ENTITY123",
          entity_type: "company"
        )

      assert fetched = CzechLegalCache.get_by_entity("ENTITY123", "company")
      assert fetched.entity_id == "ENTITY123"
      assert fetched.entity_type == "company"
    end

    test "tracks access by default" do
      {:ok, entity} =
        create_test_entity(
          entity_id: "ENTITY456",
          entity_type: "person"
        )

      assert fetched = CzechLegalCache.get_by_entity("ENTITY456", "person")
      assert fetched.access_count == 1
    end

    test "returns nil if entity_id does not match" do
      create_test_entity(entity_id: "ENTITY789", entity_type: "company")

      assert CzechLegalCache.get_by_entity("WRONG_ID", "company") == nil
    end

    test "returns nil if entity_type does not match" do
      create_test_entity(entity_id: "ENTITY999", entity_type: "company")

      assert CzechLegalCache.get_by_entity("ENTITY999", "person") == nil
    end
  end

  describe "list_cached_entities/1" do
    setup do
      # Create test entities with different priorities and types
      {:ok, hot1} = create_test_entity(priority: "hot", entity_type: "company", data_completeness: 0.9)
      {:ok, hot2} = create_test_entity(priority: "hot", entity_type: "person", data_completeness: 0.85)
      {:ok, warm1} = create_test_entity(priority: "warm", entity_type: "company", data_completeness: 0.7)
      {:ok, cold1} = create_test_entity(priority: "cold", entity_type: "company", data_completeness: 0.5)

      {:ok, entities: [hot1, hot2, warm1, cold1]}
    end

    test "lists all entities by default", %{entities: entities} do
      result = CzechLegalCache.list_cached_entities()
      assert length(result) == 4
    end

    test "filters by priority", %{entities: _entities} do
      result = CzechLegalCache.list_cached_entities(priority: "hot")
      assert length(result) == 2
      assert Enum.all?(result, fn e -> e.priority == "hot" end)
    end

    test "filters by entity_type", %{entities: _entities} do
      result = CzechLegalCache.list_cached_entities(entity_type: "company")
      assert length(result) == 3
      assert Enum.all?(result, fn e -> e.entity_type == "company" end)
    end

    test "filters by min_quality", %{entities: _entities} do
      result = CzechLegalCache.list_cached_entities(min_quality: 0.8)
      assert length(result) == 2
      assert Enum.all?(result, fn e -> e.data_completeness >= 0.8 end)
    end

    test "combines multiple filters", %{entities: _entities} do
      result =
        CzechLegalCache.list_cached_entities(
          priority: "hot",
          entity_type: "company"
        )

      assert length(result) == 1
      entity = List.first(result)
      assert entity.priority == "hot"
      assert entity.entity_type == "company"
    end

    test "respects limit option", %{entities: _entities} do
      result = CzechLegalCache.list_cached_entities(limit: 2)
      assert length(result) == 2
    end

    test "respects offset option", %{entities: _entities} do
      # Get all sorted by ID
      all_entities = CzechLegalCache.list_cached_entities(limit: 100, order_by: :id, order: :asc)

      # Get with offset
      result = CzechLegalCache.list_cached_entities(limit: 100, offset: 2, order_by: :id, order: :asc)

      assert length(result) == 2
      assert List.first(result).id == Enum.at(all_entities, 2).id
    end

    test "orders by specified field and direction", %{entities: _entities} do
      result =
        CzechLegalCache.list_cached_entities(
          order_by: :data_completeness,
          order: :asc,
          limit: 100
        )

      completeness_values = Enum.map(result, & &1.data_completeness)
      assert completeness_values == Enum.sort(completeness_values)
    end
  end

  describe "count_cached_entities/1" do
    setup do
      create_test_entity(priority: "hot", entity_type: "company")
      create_test_entity(priority: "hot", entity_type: "person")
      create_test_entity(priority: "warm", entity_type: "company")
      create_test_entity(priority: "cold", entity_type: "company")

      :ok
    end

    test "counts all entities" do
      assert CzechLegalCache.count_cached_entities() == 4
    end

    test "counts with priority filter" do
      assert CzechLegalCache.count_cached_entities(priority: "hot") == 2
    end

    test "counts with entity_type filter" do
      assert CzechLegalCache.count_cached_entities(entity_type: "company") == 3
    end

    test "counts with multiple filters" do
      assert CzechLegalCache.count_cached_entities(priority: "hot", entity_type: "company") == 1
    end
  end

  describe "update_cached_entity/2" do
    test "updates entity with valid attributes" do
      {:ok, entity} = create_test_entity()

      assert {:ok, updated} =
               CzechLegalCache.update_cached_entity(entity, %{
                 priority: "hot",
                 data_completeness: 0.95
               })

      assert updated.priority == "hot"
      assert updated.data_completeness == 0.95
    end

    test "returns error with invalid attributes" do
      {:ok, entity} = create_test_entity()

      assert {:error, changeset} =
               CzechLegalCache.update_cached_entity(entity, %{
                 priority: "invalid"
               })

      refute changeset.valid?
    end
  end

  describe "track_access/1" do
    test "increments access_count" do
      {:ok, entity} = create_test_entity()
      assert entity.access_count == 0

      {:ok, updated} = CzechLegalCache.track_access(entity)
      assert updated.access_count == 1
      assert updated.last_accessed
    end

    test "auto-promotes to warm at 10 accesses" do
      {:ok, entity} = create_test_entity(access_count: 9, priority: "cold")

      {:ok, updated} = CzechLegalCache.track_access(entity)
      assert updated.access_count == 10
      assert updated.priority == "warm"
    end

    test "auto-promotes to hot at 100 accesses" do
      {:ok, entity} = create_test_entity(access_count: 99, priority: "warm")

      {:ok, updated} = CzechLegalCache.track_access(entity)
      assert updated.access_count == 100
      assert updated.priority == "hot"
    end
  end

  describe "promote_priority/2" do
    test "promotes priority" do
      {:ok, entity} = create_test_entity(priority: "cold")

      {:ok, updated} = CzechLegalCache.promote_priority(entity, "hot")
      assert updated.priority == "hot"
    end

    test "returns error with invalid priority" do
      {:ok, entity} = create_test_entity()

      {:error, changeset} = CzechLegalCache.promote_priority(entity, "invalid")
      refute changeset.valid?
    end
  end

  describe "refresh_cache/3" do
    test "updates data and quality metrics" do
      {:ok, entity} =
        create_test_entity(
          data: %{version: 1},
          data_completeness: 0.5,
          source_count: 2
        )

      new_data = %{version: 2, additional: "info"}

      {:ok, updated} =
        CzechLegalCache.refresh_cache(entity, new_data,
          data_completeness: 0.9,
          source_count: 5,
          verification_score: 0.88
        )

      assert updated.data == %{"version" => 2, "additional" => "info"}
      assert updated.data_completeness == 0.9
      assert updated.source_count == 5
      assert updated.verification_score == 0.88
    end

    test "ignores nil optional fields" do
      {:ok, entity} =
        create_test_entity(
          data: %{version: 1},
          source_count: 3
        )

      new_data = %{version: 2}
      {:ok, updated} = CzechLegalCache.refresh_cache(entity, new_data)

      assert updated.data == %{"version" => 2}
      # Unchanged
      assert updated.source_count == 3
    end
  end

  describe "delete_cached_entity/1" do
    test "deletes entity" do
      {:ok, entity} = create_test_entity()

      assert {:ok, deleted} = CzechLegalCache.delete_cached_entity(entity)
      assert deleted.id == entity.id
      assert CzechLegalCache.get_cached_entity(entity.id) == nil
    end
  end

  describe "delete_by_pattern/1" do
    test "deletes entities matching pattern" do
      create_test_entity(cache_key: "company:111")
      create_test_entity(cache_key: "company:222")
      create_test_entity(cache_key: "person:333")

      assert {2, nil} = CzechLegalCache.delete_by_pattern("company:%")
      assert CzechLegalCache.count_cached_entities() == 1
    end

    test "returns 0 when no matches" do
      create_test_entity(cache_key: "company:111")

      assert {0, nil} = CzechLegalCache.delete_by_pattern("person:%")
      assert CzechLegalCache.count_cached_entities() == 1
    end
  end

  describe "search/2" do
    test "finds entities by full-text search" do
      {:ok, _e1} =
        create_test_entity(
          cache_key: "search:1",
          entity_id: "TEST123",
          data: %{company_name: "Acme Corporation"}
        )

      {:ok, _e2} =
        create_test_entity(
          cache_key: "search:2",
          entity_id: "TEST456",
          data: %{company_name: "Global Industries"}
        )

      # Allow time for search_vector to be generated
      :timer.sleep(100)

      # Search for "Acme"
      results = CzechLegalCache.search("Acme")
      assert results != []
      assert Enum.any?(results, fn e -> e.cache_key == "search:1" end)
    end

    test "respects limit option" do
      for i <- 1..5 do
        create_test_entity(
          cache_key: "search:many_#{i}",
          data: %{company_name: "SearchTest Corp #{i}"}
        )
      end

      :timer.sleep(100)

      results = CzechLegalCache.search("SearchTest", limit: 2)
      assert length(results) <= 2
    end
  end

  describe "evict_expired/0" do
    test "deletes expired entries" do
      past = DateTime.add(DateTime.utc_now(), -1, :day)
      future = DateTime.add(DateTime.utc_now(), 1, :day)

      {:ok, _expired} = create_test_entity(cache_key: "expired:1", expires_at: past)
      {:ok, _valid} = create_test_entity(cache_key: "valid:1", expires_at: future)
      {:ok, _no_expiry} = create_test_entity(cache_key: "no_expiry:1")

      assert {1, nil} = CzechLegalCache.evict_expired()
      assert CzechLegalCache.count_cached_entities() == 2
    end
  end

  describe "evict_stale/1" do
    test "deletes cold entries not accessed recently" do
      old_date = DateTime.add(DateTime.utc_now(), -40, :day)

      {:ok, _stale} =
        create_test_entity(
          cache_key: "stale:1",
          priority: "cold",
          last_accessed: old_date
        )

      {:ok, _active} =
        create_test_entity(
          cache_key: "active:1",
          priority: "cold",
          last_accessed: DateTime.utc_now()
        )

      assert {1, nil} = CzechLegalCache.evict_stale(days: 30)
      assert CzechLegalCache.count_cached_entities() == 1
    end

    test "respects priority filter" do
      old_date = DateTime.add(DateTime.utc_now(), -40, :day)

      {:ok, _cold_stale} =
        create_test_entity(
          priority: "cold",
          last_accessed: old_date
        )

      {:ok, _hot_stale} =
        create_test_entity(
          priority: "hot",
          last_accessed: old_date
        )

      # Only evict cold
      assert {1, nil} = CzechLegalCache.evict_stale(days: 30, priority: "cold")
      assert CzechLegalCache.count_cached_entities() == 1
    end

    test "respects limit option" do
      old_date = DateTime.add(DateTime.utc_now(), -40, :day)

      for i <- 1..5 do
        create_test_entity(
          cache_key: "stale:many_#{i}",
          priority: "cold",
          last_accessed: old_date
        )
      end

      assert {2, nil} = CzechLegalCache.evict_stale(days: 30, limit: 2)
      assert CzechLegalCache.count_cached_entities() == 3
    end
  end

  describe "auto_promote_hot_entries/0" do
    test "promotes cold to warm at 10 accesses" do
      {:ok, _e} = create_test_entity(priority: "cold", access_count: 10)

      promoted_count = CzechLegalCache.auto_promote_hot_entries()
      assert promoted_count >= 1

      # Verify promotion
      entities = CzechLegalCache.list_cached_entities(priority: "warm")
      assert entities != []
    end

    test "promotes warm to hot at 100 accesses" do
      {:ok, _e} = create_test_entity(priority: "warm", access_count: 100)

      promoted_count = CzechLegalCache.auto_promote_hot_entries()
      assert promoted_count >= 1

      # Verify promotion
      entities = CzechLegalCache.list_cached_entities(priority: "hot")
      assert entities != []
    end

    test "does not promote entries below threshold" do
      {:ok, _cold} = create_test_entity(priority: "cold", access_count: 5)
      {:ok, _warm} = create_test_entity(priority: "warm", access_count: 50)

      promoted_count = CzechLegalCache.auto_promote_hot_entries()
      assert promoted_count == 0
    end
  end

  describe "get_statistics/0" do
    test "returns correct statistics" do
      create_test_entity(priority: "hot", access_count: 150, data_completeness: 0.9, source_count: 10)
      create_test_entity(priority: "hot", access_count: 120, data_completeness: 0.85, source_count: 8)
      create_test_entity(priority: "warm", access_count: 50, data_completeness: 0.7, source_count: 5)
      create_test_entity(priority: "cold", access_count: 5, data_completeness: 0.5, source_count: 2)

      stats = CzechLegalCache.get_statistics()

      assert stats.total_entries == 4
      assert stats.hot_entries == 2
      assert stats.warm_entries == 1
      assert stats.cold_entries == 1
      assert stats.avg_access_count > 0
      assert stats.avg_data_completeness > 0
      assert stats.total_sources == 25
    end

    test "returns zeros for empty cache" do
      stats = CzechLegalCache.get_statistics()

      assert stats.total_entries == 0
      assert stats.hot_entries == 0
      assert stats.warm_entries == 0
      assert stats.cold_entries == 0
      assert stats.avg_access_count == 0.0
      assert stats.avg_data_completeness == 0.0
      assert stats.total_sources == 0
    end
  end

  describe "get_top_accessed/1" do
    test "returns top accessed entities" do
      {:ok, e1} = create_test_entity(cache_key: "top:1", access_count: 200)
      {:ok, e2} = create_test_entity(cache_key: "top:2", access_count: 150)
      {:ok, _e3} = create_test_entity(cache_key: "top:3", access_count: 50)

      result = CzechLegalCache.get_top_accessed(2)

      assert length(result) == 2
      assert List.first(result).id == e1.id
      assert Enum.at(result, 1).id == e2.id
    end
  end

  describe "get_recently_accessed/1" do
    test "returns recently accessed entities" do
      old = DateTime.add(DateTime.utc_now(), -10, :day)
      recent = DateTime.add(DateTime.utc_now(), -1, :hour)

      {:ok, _old} = create_test_entity(cache_key: "recent:old", last_accessed: old)
      {:ok, new} = create_test_entity(cache_key: "recent:new", last_accessed: recent)

      result = CzechLegalCache.get_recently_accessed(1)

      assert length(result) == 1
      assert List.first(result).id == new.id
    end

    test "filters out entities never accessed" do
      create_test_entity(cache_key: "never:1", last_accessed: nil)
      create_test_entity(cache_key: "never:2", last_accessed: nil)
      {:ok, accessed} = create_test_entity(cache_key: "accessed:1", last_accessed: DateTime.utc_now())

      result = CzechLegalCache.get_recently_accessed(10)

      assert length(result) == 1
      assert List.first(result).id == accessed.id
    end
  end

  # Test helper functions

  defp create_test_entity(attrs \\ []) do
    default_attrs = %{
      cache_key: "test:#{:rand.uniform(1_000_000)}",
      data: %{test: "data"}
    }

    merged_attrs = Enum.into(attrs, default_attrs)

    CzechLegalCache.create_cached_entity(merged_attrs)
  end
end

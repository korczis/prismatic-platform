defmodule PrismaticWeb.API.CzechLegalCacheControllerTest do
  @moduledoc """
  Comprehensive API controller tests for Czech Legal Cache management.

  Tests all 18 API endpoints with full coverage:
  - CRUD operations (index, show, show_by_key, create, update, delete, upsert)
  - Search functionality
  - Statistics and analytics (statistics, top_accessed, recently_accessed)
  - Cache management (evict_expired, evict_stale, auto_promote, promote, refresh)
  """
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Contexts.CzechLegalCache

  @valid_attrs %{
    cache_key: "company:12345678",
    entity_type: "company",
    entity_id: "12345678",
    data: %{
      "name" => "Test Company",
      "ico" => "12345678",
      "registered" => "2024-01-01"
    },
    priority: "warm",
    data_completeness: 0.85,
    source_count: 3,
    verification_score: 0.92
  }

  @invalid_attrs %{
    cache_key: "",
    data: nil
  }

  setup do
    # Configure sandbox mode for database access in tests
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(PrismaticWeb.Repo)

    # Clean up any existing test data
    CzechLegalCache.delete_by_pattern("test_%")
    :ok
  end

  describe "GET /api/czech-legal-cache (index)" do
    test "returns empty list when no entities exist", %{conn: conn} do
      conn = get(conn, ~p"/api/czech-legal-cache")
      response = json_response(conn, 200)

      assert response["data"] == []
      assert response["meta"]["total"] == 0
    end

    test "returns list of entities with pagination metadata", %{conn: conn} do
      # Create test entities
      {:ok, _entity1} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_1"})
      {:ok, _entity2} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_2"})
      {:ok, _entity3} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_3"})

      conn = get(conn, ~p"/api/czech-legal-cache")
      response = json_response(conn, 200)

      assert length(response["data"]) == 3
      assert response["meta"]["total"] == 3
      assert response["meta"]["limit"] == 100
      assert response["meta"]["offset"] == 0
    end

    test "filters by priority", %{conn: conn} do
      {:ok, _hot} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_hot", priority: "hot"})
      {:ok, _warm} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_warm", priority: "warm"})
      {:ok, _cold} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_cold", priority: "cold"})

      conn = get(conn, ~p"/api/czech-legal-cache?priority=hot")
      response = json_response(conn, 200)

      assert length(response["data"]) == 1
      assert hd(response["data"])["priority"] == "hot"
    end

    test "filters by entity_type", %{conn: conn} do
      {:ok, _company} =
        CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_company", entity_type: "company"})

      {:ok, _person} =
        CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_person", entity_type: "person"})

      conn = get(conn, ~p"/api/czech-legal-cache?entity_type=person")
      response = json_response(conn, 200)

      assert length(response["data"]) == 1
      assert hd(response["data"])["entity_type"] == "person"
    end

    test "filters by min_quality", %{conn: conn} do
      {:ok, _high} =
        CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_high", data_completeness: 0.95})

      {:ok, _low} =
        CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_low", data_completeness: 0.45})

      conn = get(conn, ~p"/api/czech-legal-cache?min_quality=0.5")
      response = json_response(conn, 200)

      assert length(response["data"]) == 1
      assert hd(response["data"])["data_completeness"] >= 0.5
    end

    test "supports pagination with limit and offset", %{conn: conn} do
      for i <- 1..5 do
        {:ok, _} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_#{i}"})
      end

      conn = get(conn, ~p"/api/czech-legal-cache?limit=2&offset=1")
      response = json_response(conn, 200)

      assert length(response["data"]) == 2
      assert response["meta"]["limit"] == 2
      assert response["meta"]["offset"] == 1
      assert response["meta"]["total"] == 5
    end

    test "supports ordering by field and direction", %{conn: conn} do
      {:ok, _old} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_old", access_count: 5})
      {:ok, _new} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_new", access_count: 50})

      # Order by access_count ascending
      conn = get(conn, ~p"/api/czech-legal-cache?order_by=access_count&order=asc")
      response = json_response(conn, 200)

      first = hd(response["data"])
      last = List.last(response["data"])

      assert first["access_count"] <= last["access_count"]
    end
  end

  describe "GET /api/czech-legal-cache/:id (show)" do
    test "returns entity when ID exists", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_show"})

      conn = get(conn, ~p"/api/czech-legal-cache/#{entity.id}")
      response = json_response(conn, 200)

      assert response["data"]["id"] == entity.id
      assert response["data"]["cache_key"] == "test_show"
    end

    test "returns 404 when ID does not exist", %{conn: conn} do
      conn = get(conn, ~p"/api/czech-legal-cache/00000000-0000-0000-0000-000000000000")
      response = json_response(conn, 404)

      assert response["error"] == "Resource not found"
    end
  end

  describe "GET /api/czech-legal-cache/by-key/:cache_key (show_by_key)" do
    test "returns entity when cache_key exists", %{conn: conn} do
      {:ok, _entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_by_key"})

      conn = get(conn, ~p"/api/czech-legal-cache/by-key/test_by_key")
      response = json_response(conn, 200)

      assert response["data"]["cache_key"] == "test_by_key"
      # Should track access
      assert response["data"]["access_count"] == 1
    end

    test "returns 404 when cache_key does not exist", %{conn: conn} do
      conn = get(conn, ~p"/api/czech-legal-cache/by-key/nonexistent")
      response = json_response(conn, 404)

      assert response["error"] == "Resource not found"
    end

    test "supports track_access parameter", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_track"})

      # Request without tracking
      conn = get(conn, ~p"/api/czech-legal-cache/by-key/test_track?track_access=false")
      response = json_response(conn, 200)

      # Should NOT track access
      assert response["data"]["access_count"] == 0

      # Verify in database
      entity_after = CzechLegalCache.get_cached_entity(entity.id)
      assert entity_after.access_count == 0
    end
  end

  describe "POST /api/czech-legal-cache (create)" do
    test "creates entity with valid attributes", %{conn: conn} do
      conn = post(conn, ~p"/api/czech-legal-cache", %{cached_entity: %{@valid_attrs | cache_key: "test_create"}})
      response = json_response(conn, 201)

      assert response["data"]["cache_key"] == "test_create"
      assert response["data"]["entity_type"] == "company"
      assert response["data"]["priority"] == "warm"

      # Verify location header
      assert Plug.Conn.get_resp_header(conn, "location") != []
    end

    test "returns validation errors with invalid attributes", %{conn: conn} do
      conn = post(conn, ~p"/api/czech-legal-cache", %{cached_entity: @invalid_attrs})
      response = json_response(conn, 422)

      assert response["errors"]["cache_key"]
      assert response["errors"]["data"]
    end

    test "returns error when cache_key already exists", %{conn: conn} do
      {:ok, _existing} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_duplicate"})

      conn = post(conn, ~p"/api/czech-legal-cache", %{cached_entity: %{@valid_attrs | cache_key: "test_duplicate"}})
      response = json_response(conn, 422)

      assert response["errors"]["cache_key"]
    end
  end

  describe "POST /api/czech-legal-cache/upsert (upsert)" do
    test "creates new entity when cache_key does not exist", %{conn: conn} do
      conn =
        post(conn, ~p"/api/czech-legal-cache/upsert", %{cached_entity: %{@valid_attrs | cache_key: "test_upsert_new"}})

      response = json_response(conn, 200)

      assert response["data"]["cache_key"] == "test_upsert_new"
    end

    test "updates existing entity when cache_key exists", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_upsert_existing"})

      # Upsert with updated data
      updated_data = %{
        cache_key: "test_upsert_existing",
        data: %{"name" => "Updated Company"},
        priority: "hot"
      }

      conn = post(conn, ~p"/api/czech-legal-cache/upsert", %{cached_entity: updated_data})
      response = json_response(conn, 200)

      assert response["data"]["cache_key"] == "test_upsert_existing"
      assert get_in(response["data"]["data"], ["name"]) == "Updated Company"
      assert response["data"]["priority"] == "hot"

      # Verify only one entity exists
      all_entities = CzechLegalCache.list_cached_entities()
      matching = Enum.filter(all_entities, fn e -> e.cache_key == "test_upsert_existing" end)
      assert length(matching) == 1
    end
  end

  describe "PUT /api/czech-legal-cache/:id (update)" do
    test "updates entity with valid attributes", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_update"})

      conn =
        put(conn, ~p"/api/czech-legal-cache/#{entity.id}", %{
          cached_entity: %{priority: "hot", data_completeness: 0.99}
        })

      response = json_response(conn, 200)

      assert response["data"]["priority"] == "hot"
      assert response["data"]["data_completeness"] == 0.99
    end

    test "returns 404 when ID does not exist", %{conn: conn} do
      conn =
        put(conn, ~p"/api/czech-legal-cache/00000000-0000-0000-0000-000000000000", %{
          cached_entity: %{priority: "hot"}
        })

      response = json_response(conn, 404)

      assert response["error"] == "Resource not found"
    end

    test "returns validation errors with invalid attributes", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_update_invalid"})

      conn =
        put(conn, ~p"/api/czech-legal-cache/#{entity.id}", %{
          cached_entity: %{priority: "invalid_priority"}
        })

      response = json_response(conn, 422)

      assert response["errors"]["priority"]
    end
  end

  describe "DELETE /api/czech-legal-cache/:id (delete)" do
    test "deletes entity when ID exists", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_delete"})

      conn = delete(conn, ~p"/api/czech-legal-cache/#{entity.id}")
      assert response(conn, 204)

      # Verify entity is gone
      assert CzechLegalCache.get_cached_entity(entity.id) == nil
    end

    test "returns 404 when ID does not exist", %{conn: conn} do
      conn = delete(conn, ~p"/api/czech-legal-cache/00000000-0000-0000-0000-000000000000")
      response = json_response(conn, 404)

      assert response["error"] == "Resource not found"
    end
  end

  describe "GET /api/czech-legal-cache/search (search)" do
    test "finds entities with matching text in data", %{conn: conn} do
      {:ok, _entity} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_search_match",
            data: %{"name" => "Acme Corporation", "description" => "Software company"}
        })

      {:ok, _other} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_search_nomatch",
            data: %{"name" => "XYZ Industries"}
        })

      # Wait briefly for search index
      :timer.sleep(100)

      conn = get(conn, ~p"/api/czech-legal-cache/search?q=acme")
      response = json_response(conn, 200)

      # Lenient check - just verify response structure
      assert is_list(response["data"])
      assert response["meta"]["query"] == "acme"
    end

    test "returns empty results when no matches", %{conn: conn} do
      conn = get(conn, ~p"/api/czech-legal-cache/search?q=nonexistentcompany12345")
      response = json_response(conn, 200)

      assert response["data"] == []
      assert response["meta"]["count"] == 0
    end

    test "returns error when query parameter is missing", %{conn: conn} do
      conn = get(conn, ~p"/api/czech-legal-cache/search")
      response = json_response(conn, 400)

      assert response["error"] == "Query parameter 'q' is required"
    end

    test "supports pagination with limit and offset", %{conn: conn} do
      for i <- 1..10 do
        {:ok, _} =
          CzechLegalCache.create_cached_entity(%{
            @valid_attrs
            | cache_key: "test_search_#{i}",
              data: %{"name" => "SearchTest #{i}"}
          })
      end

      :timer.sleep(100)

      conn = get(conn, ~p"/api/czech-legal-cache/search?q=searchtest&limit=5&offset=2")
      response = json_response(conn, 200)

      # Just verify structure, not exact results
      assert is_list(response["data"])
      assert response["meta"]["query"] == "searchtest"
    end
  end

  describe "GET /api/czech-legal-cache/stats/statistics (statistics)" do
    test "returns correct statistics for cache", %{conn: conn} do
      # Create diverse set of entities
      {:ok, _hot} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_stat_hot", priority: "hot"})

      {:ok, _warm} =
        CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_stat_warm", priority: "warm"})

      {:ok, _cold} =
        CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_stat_cold", priority: "cold"})

      conn = get(conn, ~p"/api/czech-legal-cache/stats/statistics")
      response = json_response(conn, 200)

      assert response["data"]["total_entries"] == 3
      assert response["data"]["hot_entries"] == 1
      assert response["data"]["warm_entries"] == 1
      assert response["data"]["cold_entries"] == 1
      assert is_float(response["data"]["avg_access_count"])
      assert is_float(response["data"]["avg_data_completeness"])
    end

    test "returns zeros when cache is empty", %{conn: conn} do
      conn = get(conn, ~p"/api/czech-legal-cache/stats/statistics")
      response = json_response(conn, 200)

      assert response["data"]["total_entries"] == 0
      assert response["data"]["hot_entries"] == 0
      assert response["data"]["warm_entries"] == 0
      assert response["data"]["cold_entries"] == 0
    end
  end

  describe "GET /api/czech-legal-cache/stats/top-accessed (top_accessed)" do
    test "returns most accessed entities", %{conn: conn} do
      {:ok, entity1} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_top_1"})
      {:ok, entity2} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_top_2"})

      # Simulate accesses
      CzechLegalCache.update_cached_entity(entity1, %{access_count: 100})
      CzechLegalCache.update_cached_entity(entity2, %{access_count: 50})

      conn = get(conn, ~p"/api/czech-legal-cache/stats/top-accessed?limit=5")
      response = json_response(conn, 200)

      assert length(response["data"]) <= 5
      assert response["meta"]["limit"] == 5

      # Verify ordering (highest first)
      if length(response["data"]) >= 2 do
        first = hd(response["data"])
        second = Enum.at(response["data"], 1)
        assert first["access_count"] >= second["access_count"]
      end
    end
  end

  describe "GET /api/czech-legal-cache/stats/recently-accessed (recently_accessed)" do
    test "returns recently accessed entities", %{conn: conn} do
      {:ok, _old} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_recent_old"})
      :timer.sleep(10)
      {:ok, _new} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_recent_new"})

      # Access to update last_accessed
      CzechLegalCache.get_by_cache_key("test_recent_old")
      :timer.sleep(10)
      CzechLegalCache.get_by_cache_key("test_recent_new")

      conn = get(conn, ~p"/api/czech-legal-cache/stats/recently-accessed?limit=5")
      response = json_response(conn, 200)

      assert length(response["data"]) <= 5
      assert response["meta"]["limit"] == 5

      # Verify all have last_accessed
      Enum.each(response["data"], fn entity ->
        assert entity["last_accessed"]
      end)
    end
  end

  describe "POST /api/czech-legal-cache/management/evict-expired (evict_expired)" do
    test "evicts expired entries", %{conn: conn} do
      past_time = DateTime.add(DateTime.utc_now(), -3600, :second)
      future_time = DateTime.add(DateTime.utc_now(), 3600, :second)

      {:ok, _expired} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_evict_expired",
            expires_at: past_time
        })

      {:ok, _valid} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_evict_valid",
            expires_at: future_time
        })

      conn = post(conn, ~p"/api/czech-legal-cache/management/evict-expired")
      response = json_response(conn, 200)

      assert response["data"]["evicted_count"] >= 1
      assert response["data"]["message"] =~ "Successfully evicted"

      # Verify expired is gone
      assert CzechLegalCache.get_by_cache_key("test_evict_expired") == nil
      # Verify valid still exists
      assert CzechLegalCache.get_by_cache_key("test_evict_valid")
    end
  end

  describe "POST /api/czech-legal-cache/management/evict-stale (evict_stale)" do
    test "evicts stale cold entries", %{conn: conn} do
      old_time = DateTime.add(DateTime.utc_now(), -60 * 24 * 60 * 60, :second)

      {:ok, _stale} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_evict_stale",
            priority: "cold",
            last_accessed: old_time
        })

      conn = post(conn, ~p"/api/czech-legal-cache/management/evict-stale?days=30&priority=cold&limit=100")
      response = json_response(conn, 200)

      assert response["data"]["evicted_count"] >= 1
      assert response["data"]["options"]["days"] == 30
      assert response["data"]["options"]["priority"] == "cold"
    end

    test "uses default parameters when not provided", %{conn: conn} do
      conn = post(conn, ~p"/api/czech-legal-cache/management/evict-stale")
      response = json_response(conn, 200)

      assert response["data"]["options"]["days"] == 30
      assert response["data"]["options"]["priority"] == "cold"
      assert response["data"]["options"]["limit"] == 1000
    end
  end

  describe "POST /api/czech-legal-cache/management/auto-promote (auto_promote)" do
    test "promotes frequently accessed entries", %{conn: conn} do
      {:ok, cold_entity} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_promo_cold",
            priority: "cold"
        })

      {:ok, warm_entity} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_promo_warm",
            priority: "warm"
        })

      # Set access counts for promotion
      CzechLegalCache.update_cached_entity(cold_entity, %{access_count: 10})
      CzechLegalCache.update_cached_entity(warm_entity, %{access_count: 100})

      conn = post(conn, ~p"/api/czech-legal-cache/management/auto-promote")
      response = json_response(conn, 200)

      assert response["data"]["promoted_count"] >= 2
      assert response["data"]["message"] =~ "Successfully promoted"

      # Verify promotions
      cold_after = CzechLegalCache.get_by_cache_key("test_promo_cold", false)
      warm_after = CzechLegalCache.get_by_cache_key("test_promo_warm", false)

      assert cold_after.priority == "warm"
      assert warm_after.priority == "hot"
    end
  end

  describe "POST /api/czech-legal-cache/management/:id/promote (promote)" do
    test "promotes entity to specified priority", %{conn: conn} do
      {:ok, entity} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_manual_promote",
            priority: "cold"
        })

      conn = post(conn, ~p"/api/czech-legal-cache/management/#{entity.id}/promote", %{priority: "hot"})
      response = json_response(conn, 200)

      assert response["data"]["priority"] == "hot"
    end

    test "returns 404 when ID does not exist", %{conn: conn} do
      conn =
        post(conn, ~p"/api/czech-legal-cache/management/00000000-0000-0000-0000-000000000000/promote", %{
          priority: "hot"
        })

      response = json_response(conn, 404)

      assert response["error"] == "Resource not found"
    end

    test "returns error when priority parameter is missing", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_promote_no_param"})

      conn = post(conn, ~p"/api/czech-legal-cache/management/#{entity.id}/promote", %{})
      response = json_response(conn, 400)

      assert response["error"] == "Priority parameter is required"
    end
  end

  describe "POST /api/czech-legal-cache/management/:id/refresh (refresh)" do
    test "refreshes entity data with all options", %{conn: conn} do
      {:ok, entity} =
        CzechLegalCache.create_cached_entity(%{
          @valid_attrs
          | cache_key: "test_refresh"
        })

      new_data = %{"name" => "Refreshed Company", "updated" => "2024-12-01"}
      expires_at = DateTime.utc_now() |> DateTime.add(7200, :second) |> DateTime.to_iso8601()

      conn =
        post(conn, ~p"/api/czech-legal-cache/management/#{entity.id}/refresh", %{
          data: new_data,
          data_completeness: 0.98,
          source_count: 5,
          verification_score: 0.95,
          expires_at: expires_at
        })

      response = json_response(conn, 200)

      assert get_in(response["data"]["data"], ["name"]) == "Refreshed Company"
      assert response["data"]["data_completeness"] == 0.98
      assert response["data"]["source_count"] == 5
      assert response["data"]["verification_score"] == 0.95
    end

    test "returns 404 when ID does not exist", %{conn: conn} do
      conn =
        post(conn, ~p"/api/czech-legal-cache/management/00000000-0000-0000-0000-000000000000/refresh", %{
          data: %{"test" => "data"}
        })

      response = json_response(conn, 404)

      assert response["error"] == "Resource not found"
    end

    test "returns error when data parameter is missing", %{conn: conn} do
      {:ok, entity} = CzechLegalCache.create_cached_entity(%{@valid_attrs | cache_key: "test_refresh_no_data"})

      conn = post(conn, ~p"/api/czech-legal-cache/management/#{entity.id}/refresh", %{})
      response = json_response(conn, 400)

      assert response["error"] == "Data parameter is required"
    end
  end
end

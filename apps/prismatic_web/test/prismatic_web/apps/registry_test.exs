defmodule PrismaticWeb.Apps.RegistryTest do
  use PrismaticWeb.DataCase, async: false

  alias PrismaticWeb.Apps.Registry
  alias PrismaticWeb.Schemas.AppRegistry

  setup do
    # Start the registry for testing
    start_supervised!(Registry)
    :ok
  end

  describe "cache_app/1 and get_app_by_id/1" do
    test "caches and retrieves app by ID" do
      app = build_app_registry(id: Ecto.UUID.generate())

      Registry.cache_app(app)

      assert {:ok, cached_app} = Registry.get_app_by_id(app.id)
      assert cached_app.id == app.id
      assert cached_app.name == app.name
    end

    test "returns not_found for non-existent ID" do
      assert {:error, :not_found} = Registry.get_app_by_id(Ecto.UUID.generate())
    end
  end

  describe "get_app_by_slug/1" do
    test "caches and retrieves app by slug" do
      app = build_app_registry(slug: "test-app")

      Registry.cache_app(app)

      assert {:ok, cached_app} = Registry.get_app_by_slug("test-app")
      assert cached_app.slug == app.slug
      assert cached_app.name == app.name
    end

    test "returns not_found for non-existent slug" do
      assert {:error, :not_found} = Registry.get_app_by_slug("non-existent")
    end
  end

  describe "get_apps_by_capability/1" do
    test "returns apps with specific capability" do
      ops_app = build_app_registry(capabilities: ["ops", "monitoring"])
      analytics_app = build_app_registry(capabilities: ["analytics"])

      Registry.cache_app(ops_app)
      Registry.cache_app(analytics_app)

      ops_apps = Registry.get_apps_by_capability("ops")
      assert length(ops_apps) == 1
      assert hd(ops_apps).id == ops_app.id

      analytics_apps = Registry.get_apps_by_capability("analytics")
      assert length(analytics_apps) == 1
      assert hd(analytics_apps).id == analytics_app.id
    end

    test "returns empty list for non-existent capability" do
      apps = Registry.get_apps_by_capability("non-existent")
      assert apps == []
    end
  end

  describe "evict_app/1" do
    test "removes app from all caches" do
      app = build_app_registry(id: Ecto.UUID.generate(), slug: "test-app", capabilities: ["ops"])

      Registry.cache_app(app)
      assert {:ok, _} = Registry.get_app_by_id(app.id)
      assert {:ok, _} = Registry.get_app_by_slug(app.slug)

      Registry.evict_app(app.id)

      assert {:error, :not_found} = Registry.get_app_by_id(app.id)
      assert {:error, :not_found} = Registry.get_app_by_slug(app.slug)
    end
  end

  describe "evict_app_by_slug/1" do
    test "removes app by slug" do
      app = build_app_registry(slug: "test-app")

      Registry.cache_app(app)
      assert {:ok, _} = Registry.get_app_by_slug("test-app")

      Registry.evict_app_by_slug("test-app")

      assert {:error, :not_found} = Registry.get_app_by_slug("test-app")
    end
  end

  describe "clear_cache/0" do
    test "clears all cached data" do
      app1 = build_app_registry(id: Ecto.UUID.generate(), slug: "app1")
      app2 = build_app_registry(id: Ecto.UUID.generate(), slug: "app2")

      Registry.cache_app(app1)
      Registry.cache_app(app2)

      assert {:ok, _} = Registry.get_app_by_id(app1.id)
      assert {:ok, _} = Registry.get_app_by_id(app2.id)

      Registry.clear_cache()

      assert {:error, :not_found} = Registry.get_app_by_id(app1.id)
      assert {:error, :not_found} = Registry.get_app_by_id(app2.id)
    end
  end

  describe "get_stats/0" do
    test "returns cache statistics" do
      app = build_app_registry(id: Ecto.UUID.generate())

      # Generate some cache activity
      Registry.cache_app(app)
      # hit
      Registry.get_app_by_id(app.id)
      # miss
      Registry.get_app_by_id(Ecto.UUID.generate())

      stats = Registry.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_hits)
      assert Map.has_key?(stats, :total_misses)
      assert Map.has_key?(stats, :hit_rate)
      assert Map.has_key?(stats, :cache_size_by_id)
      assert stats.total_hits >= 1
      assert stats.total_misses >= 1
    end
  end

  describe "concurrent access" do
    test "handles concurrent cache operations safely" do
      app = build_app_registry(id: Ecto.UUID.generate())

      # Spawn multiple processes to test concurrent access
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Registry.cache_app(%{app | name: "App #{i}"})
            Registry.get_app_by_id(app.id)
          end)
        end

      results = Task.await_many(tasks)

      # All operations should complete successfully
      assert length(results) == 10

      Enum.each(results, fn result ->
        assert {:ok, _app} = result
      end)
    end
  end
end

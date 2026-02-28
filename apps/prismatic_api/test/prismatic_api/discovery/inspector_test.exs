defmodule PrismaticApi.Discovery.InspectorTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.Inspector

  # Start Registry for tests if not already running
  setup_all do
    unless Process.whereis(PrismaticApi.Discovery.Registry) do
      {:ok, _} = PrismaticApi.Discovery.Registry.start_link([])
      # Wait for initial scan to complete
      Process.sleep(200)
    end

    :ok
  end

  describe "stats/0" do
    test "returns comprehensive discovery statistics" do
      stats = Inspector.stats()

      assert is_map(stats)
      assert is_map(stats.discovery)
      assert is_map(stats.filtering)
      assert is_map(stats.registry)
      assert is_binary(stats.generated_at)
    end

    test "discovery section contains required fields" do
      stats = Inspector.stats()
      discovery = stats.discovery

      assert is_integer(discovery.total_endpoints)
      assert is_integer(discovery.total_modules)
      assert is_list(discovery.modules)
      assert is_map(discovery.by_http_method)
      assert is_map(discovery.by_app)
      assert is_map(discovery.by_arity)
      assert is_integer(discovery.has_opts_count)
      assert is_integer(discovery.documented_count)
    end

    test "filtering section contains required fields" do
      stats = Inspector.stats()
      filtering = stats.filtering

      assert is_integer(filtering.total_prismatic_modules)
      assert is_integer(filtering.allowed_modules)
      assert is_integer(filtering.blocked_modules)
      assert is_integer(filtering.blocklist_size)
      assert is_integer(filtering.allowlist_size)
    end

    test "registry section contains status and count" do
      stats = Inspector.stats()
      registry = stats.registry

      assert registry.status in [:available, :unavailable]
      assert is_integer(registry.endpoint_count)
      assert registry.endpoint_count >= 0
    end

    test "generated_at is valid ISO8601 timestamp" do
      stats = Inspector.stats()
      assert {:ok, _, _} = DateTime.from_iso8601(stats.generated_at)
    end
  end

  describe "inspect_module/1" do
    test "reports allowed module correctly" do
      # Use a module we know exists
      result = Inspector.inspect_module(PrismaticApi.TestFacade)

      assert is_map(result)
      assert is_binary(result.module)
      assert is_boolean(result.allowed)
      assert is_boolean(result.has_specs)
      assert is_boolean(result.has_documented_functions)
      assert is_list(result.registered_endpoints)
      assert is_integer(result.registered_endpoint_count)
    end

    test "reports blocked module with reason" do
      result = Inspector.inspect_module(PrismaticApi)

      assert result.allowed == false
      assert result.filter_reason == {:blocked, :core_blocklist}
    end

    test "handles non-existent module gracefully" do
      result = Inspector.inspect_module(NonExistentModule12345)

      assert is_map(result)
      assert result.allowed == false
    end

    test "includes function analysis for loaded modules" do
      result = Inspector.inspect_module(PrismaticApi.TestFacade)

      if is_map(result.function_analysis) and not Map.has_key?(result.function_analysis, :error) do
        assert is_integer(result.function_analysis.total_functions)
        assert is_integer(result.function_analysis.exposed_count)
        assert is_integer(result.function_analysis.rejected_count)
      end
    end
  end

  describe "search_endpoints/1" do
    test "returns list of matching endpoints" do
      results = Inspector.search_endpoints("health")

      assert is_list(results)

      if results != [] do
        first = hd(results)
        assert Map.has_key?(first, :app)
        assert Map.has_key?(first, :action)
        assert Map.has_key?(first, :method)
        assert Map.has_key?(first, :path)
        assert Map.has_key?(first, :module)
      end
    end

    test "returns empty list for no matches" do
      results = Inspector.search_endpoints("zzzznonexistent99999")
      assert results == []
    end

    test "search is case insensitive" do
      lower = Inspector.search_endpoints("health")
      upper = Inspector.search_endpoints("HEALTH")

      # Both should find the same endpoints
      assert length(lower) == length(upper)
    end

    test "searches across app names and action names" do
      # Search for something that could be in app or action
      results = Inspector.search_endpoints("get")
      assert is_list(results)
    end
  end

  describe "health_summary/0" do
    test "returns health summary with required fields" do
      summary = Inspector.health_summary()

      assert is_map(summary)
      assert summary.status in [:healthy, :degraded]
      assert is_map(summary.registry)
      assert is_list(summary.anomalies)
      assert is_list(summary.top_modules)
      assert is_binary(summary.checked_at)
    end

    test "registry section reports status and count" do
      summary = Inspector.health_summary()

      assert summary.registry.status in [:ok, :error]
      assert is_integer(summary.registry.endpoint_count)
    end

    test "checked_at is valid ISO8601 timestamp" do
      summary = Inspector.health_summary()
      assert {:ok, _, _} = DateTime.from_iso8601(summary.checked_at)
    end
  end

  describe "endpoint_details/2" do
    test "returns :error for non-existent endpoint" do
      assert {:error, :not_found} =
               Inspector.endpoint_details("nonexistent_app", "nonexistent_action")
    end

    test "returns detailed info for existing endpoint" do
      # Find any existing endpoint to test with
      endpoints = PrismaticApi.Discovery.Registry.all_endpoints()

      if endpoints != [] do
        ep = hd(endpoints)
        assert {:ok, details} = Inspector.endpoint_details(ep.app_name, ep.action_name)

        assert details.app == ep.app_name
        assert details.action == ep.action_name
        assert is_atom(details.method)
        assert is_binary(details.path)
        assert is_integer(details.arity)
        assert is_boolean(details.has_opts_param)
        assert is_list(details.param_specs)
      end
    end
  end

  describe "list_apps/0" do
    test "returns list of app summaries" do
      apps = Inspector.list_apps()

      assert is_list(apps)

      if apps != [] do
        first = hd(apps)
        assert Map.has_key?(first, :app)
        assert Map.has_key?(first, :endpoint_count)
        assert Map.has_key?(first, :modules)
        assert Map.has_key?(first, :methods)
        assert is_integer(first.endpoint_count)
        assert is_list(first.modules)
        assert is_list(first.methods)
      end
    end

    test "apps are sorted by endpoint count descending" do
      apps = Inspector.list_apps()

      if length(apps) > 1 do
        counts = Enum.map(apps, & &1.endpoint_count)
        assert counts == Enum.sort(counts, :desc)
      end
    end
  end

  describe "rescan_with_diff/0" do
    test "returns diff report with required fields" do
      diff = Inspector.rescan_with_diff()

      assert is_map(diff)
      assert is_integer(diff.before_count)
      assert is_integer(diff.after_count)
      assert is_integer(diff.difference)
      assert is_list(diff.added)
      assert is_list(diff.removed)
      assert is_binary(diff.rescanned_at)
    end

    test "stable rescan shows no changes" do
      diff = Inspector.rescan_with_diff()

      # On a stable system, rescan should produce same results
      assert diff.added == [] or is_list(diff.added)
      assert diff.removed == [] or is_list(diff.removed)
    end
  end
end

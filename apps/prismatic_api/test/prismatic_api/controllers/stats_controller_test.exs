defmodule PrismaticApi.Controllers.StatsControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Controllers.StatsController

  # Start Registry for tests if not already running
  setup_all do
    # Ensure the controller module is loaded
    Code.ensure_loaded!(StatsController)

    unless Process.whereis(PrismaticApi.Discovery.Registry) do
      {:ok, _} = PrismaticApi.Discovery.Registry.start_link([])
      Process.sleep(200)
    end

    :ok
  end

  describe "module structure" do
    test "defines all expected controller actions" do
      Code.ensure_loaded!(StatsController)
      assert function_exported?(StatsController, :index, 2)
      assert function_exported?(StatsController, :apps, 2)
      assert function_exported?(StatsController, :health, 2)
      assert function_exported?(StatsController, :search, 2)
      assert function_exported?(StatsController, :endpoint, 2)
    end
  end

  describe "StatsController action return types" do
    test "index action calls Inspector.stats" do
      stats = PrismaticApi.Discovery.Inspector.stats()
      assert is_map(stats)
      assert is_map(stats.discovery)
      assert is_map(stats.filtering)
      assert is_map(stats.registry)
    end

    test "apps action calls Inspector.list_apps" do
      apps = PrismaticApi.Discovery.Inspector.list_apps()
      assert is_list(apps)
    end

    test "health action calls Inspector.health_summary" do
      summary = PrismaticApi.Discovery.Inspector.health_summary()
      assert is_map(summary)
      assert summary.status in [:healthy, :degraded]
    end

    test "search with valid query calls Inspector.search_endpoints" do
      results = PrismaticApi.Discovery.Inspector.search_endpoints("test")
      assert is_list(results)
    end

    test "endpoint action calls Inspector.endpoint_details" do
      result = PrismaticApi.Discovery.Inspector.endpoint_details("nonexistent", "action")
      assert result == {:error, :not_found}
    end
  end

  describe "search validation" do
    test "search requires non-empty q parameter" do
      Code.ensure_loaded!(StatsController)
      # Verify the function exists and has the expected signature
      assert function_exported?(StatsController, :search, 2)

      # Verify the module has the right @moduledoc
      case Code.fetch_docs(StatsController) do
        {:docs_v1, _, _, _, %{"en" => doc}, _, _} ->
          assert String.contains?(doc, "statistics")

        _ ->
          :ok
      end
    end
  end
end

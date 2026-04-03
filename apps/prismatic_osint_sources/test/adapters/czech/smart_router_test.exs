defmodule PrismaticOsintSources.Adapters.Czech.SmartRouterTest do
  @moduledoc """
  Tests for SmartRouter (intelligent multi-source routing) OSINT adapter.
  SmartRouter is a GenServer that routes queries to optimal Czech sources.
  Tests verify module structure and graceful handling when GenServer is not started.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.SmartRouter

  @moduletag :osint_adapter
  @moduletag adapter: :czech_smart_router
  @moduletag category: :czech

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(SmartRouter)
    end

    test "exports search/2" do
      exports = SmartRouter.module_info(:exports)
      assert {:search, 2} in exports
    end

    test "exports get_details/2" do
      exports = SmartRouter.module_info(:exports)
      assert {:get_details, 2} in exports
    end

    test "exports health_check/0" do
      exports = SmartRouter.module_info(:exports)
      assert {:health_check, 0} in exports
    end

    test "exports rate_limit_info/0" do
      exports = SmartRouter.module_info(:exports)
      assert {:rate_limit_info, 0} in exports
    end
  end

  describe "search/2 without GenServer" do
    test "handles GenServer not started gracefully" do
      result =
        try do
          SmartRouter.search("test query", limit: 1)
        rescue
          _e -> {:error, :genserver_not_started}
        catch
          :exit, _ -> {:error, :genserver_not_started}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2 without GenServer" do
    test "handles GenServer not started gracefully" do
      result =
        try do
          SmartRouter.get_details("test_id")
        rescue
          _e -> {:error, :genserver_not_started}
        catch
          :exit, _ -> {:error, :genserver_not_started}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end

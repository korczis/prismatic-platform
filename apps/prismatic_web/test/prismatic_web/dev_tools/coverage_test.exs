defmodule PrismaticWeb.DevTools.CoverageTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.DevTools.Coverage

  describe "get_config/0" do
    test "returns tool configuration" do
      config = Coverage.get_config()

      assert config.slug == "coverage"
      assert config.title == "Test Coverage"
      assert config.icon == "hero-shield-check"
      assert is_binary(config.description)
      assert config.route == "/dev/coverage"
    end
  end

  describe "get_summary/0" do
    test "delegates to DataLoader and returns {:ok, map}" do
      result = Coverage.get_summary()
      assert {:ok, summary} = result
      assert is_map(summary)
      assert Map.has_key?(summary, :total_apps)
      assert Map.has_key?(summary, :percentage)
    end
  end

  describe "refresh/0" do
    test "delegates to DataLoader" do
      assert Coverage.refresh() == :ok
    end
  end
end

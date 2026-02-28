defmodule PrismaticOsintCore.Tools.ResolverTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Tools.Resolver

  describe "resolve/2" do
    test "finds tool in system PATH" do
      # 'ls' should always exist
      case Resolver.resolve("ls") do
        {:ok, path} ->
          assert String.ends_with?(path, "/ls") or String.ends_with?(path, "ls")

        {:tool_unavailable, _} ->
          # This would be very unusual
          flunk("Expected 'ls' to be found in PATH")
      end
    end

    test "returns tool_unavailable for missing tool" do
      {:tool_unavailable, signal} = Resolver.resolve("nonexistent_tool_xyz123")

      assert signal.type == :tool_unavailable
      assert signal.tool == "nonexistent_tool_xyz123"
      assert is_binary(signal.hint)
    end
  end

  describe "available?/2" do
    test "returns true for available system tool" do
      assert Resolver.available?("ls")
    end

    test "returns false for unavailable tool" do
      refute Resolver.available?("nonexistent_tool_xyz123")
    end
  end

  describe "availability_summary/1" do
    test "returns summary with counts" do
      summary = Resolver.availability_summary()

      assert is_integer(summary.total)
      assert is_integer(summary.available)
      assert is_integer(summary.unavailable)
      assert summary.total == summary.available + summary.unavailable
      assert is_map(summary.tools)
    end

    test "includes tool status details" do
      summary = Resolver.availability_summary()

      # Check structure of tools map
      Enum.each(summary.tools, fn {name, info} ->
        assert is_binary(name)
        assert info.status in [:available, :unavailable]
      end)
    end
  end

  describe "list_external_tools/1" do
    test "returns empty list when bin/external doesn't exist" do
      # With a non-existent path
      tools = Resolver.list_external_tools(project_root: "/nonexistent/path")
      assert tools == []
    end
  end

  describe "get_version/2" do
    test "returns :unknown for tool without version support" do
      case Resolver.get_version("nonexistent_tool") do
        {:tool_unavailable, _} -> :ok
        :unknown -> :ok
      end
    end
  end
end

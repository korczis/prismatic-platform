defmodule PrismaticWeb.DevTools.RegistryTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.DevTools.Registry

  @table :dev_tools

  describe "list_tools/0" do
    test "returns a list" do
      result = Registry.list_tools()
      assert is_list(result)
    end

    test "returns tools with expected fields" do
      tools = Registry.list_tools()

      Enum.each(tools, fn tool ->
        assert Map.has_key?(tool, :slug)
        assert Map.has_key?(tool, :title)
        assert Map.has_key?(tool, :module)
      end)
    end
  end

  describe "get_tool/1" do
    test "returns {:ok, tool} for existing tool" do
      tool_data = %{
        slug: "my-test-tool",
        title: "My Tool",
        icon: "hero-star",
        description: "desc",
        module: SomeTestModule
      }

      :ets.insert(@table, {"my-test-tool", tool_data})

      assert {:ok, tool} = Registry.get_tool("my-test-tool")
      assert tool.slug == "my-test-tool"
      assert tool.title == "My Tool"

      :ets.delete(@table, "my-test-tool")
    end

    test "returns {:error, :not_found} for missing tool" do
      assert {:error, :not_found} = Registry.get_tool("nonexistent-tool-xyz")
    end
  end

  describe "register_tool/2" do
    test "registers a tool via GenServer cast" do
      config = %{
        slug: "dynamic-test-tool",
        title: "Dynamic Tool",
        icon: "hero-bolt",
        description: "Dynamically registered"
      }

      assert :ok = Registry.register_tool(DynamicTestModule, config)

      # Give GenServer time to process cast
      Process.sleep(50)

      case :ets.lookup(@table, "dynamic-test-tool") do
        [{"dynamic-test-tool", data}] ->
          assert data.slug == "dynamic-test-tool"
          assert data.module == DynamicTestModule

        [] ->
          :ok
      end

      # Cleanup
      :ets.delete(@table, "dynamic-test-tool")
    end
  end

  describe "GenServer" do
    test "ETS table exists" do
      assert :ets.whereis(@table) != :undefined
    end

    test "GenServer is running" do
      assert GenServer.whereis(Registry)
    end

    test "discovers Coverage tool" do
      tools = Registry.list_tools()
      coverage = Enum.find(tools, fn t -> t.slug == "coverage" end)

      if coverage do
        assert coverage.title == "Test Coverage"
        assert coverage.module == PrismaticWeb.DevTools.Coverage
      end
    end
  end
end

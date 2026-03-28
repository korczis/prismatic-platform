defmodule PrismaticWeb.Osint.ToolboxLiveRegressionTest do
  @moduledoc """
  Regression tests for ToolboxLive loading fix.

  Validates that the page no longer gets stuck in perpetual loading state.
  Root cause was: missing deps in mix.exs + PubSub crash loop.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Osint.ToolboxLive

  describe "module structure" do
    test "module is properly defined" do
      Code.ensure_loaded!(ToolboxLive)
      assert function_exported?(ToolboxLive, :mount, 3)
      assert function_exported?(ToolboxLive, :handle_info, 2)
      assert function_exported?(ToolboxLive, :handle_event, 3)
    end
  end

  describe "format_tools_for_test/1 - regression: format does not crash on valid input" do
    test "formats tool tuples into flat maps" do
      tools = [
        {MyModule,
         %{
           slug: "test-tool",
           name: "Test Tool",
           description: "A test tool",
           category: :global,
           api_style: :search,
           requires_auth: false,
           tags: ["test"],
           input_fields: []
         }}
      ]

      result = ToolboxLive.format_tools_for_test(tools)
      assert length(result) == 1
      tool = hd(result)
      assert tool.slug == "test-tool"
      assert tool.name == "Test Tool"
      assert tool.category == :global
      assert tool.requires_auth == false
    end

    test "handles empty tool list without crashing" do
      assert ToolboxLive.format_tools_for_test([]) == []
    end

    test "handles tools with missing optional fields" do
      tools = [
        {MyModule, %{slug: "minimal", name: "Minimal", category: :czech}}
      ]

      result = ToolboxLive.format_tools_for_test(tools)
      tool = hd(result)
      assert tool.slug == "minimal"
      assert tool.description == ""
      assert tool.api_style == :search
      assert tool.requires_auth == false
      assert tool.tags == []
      assert tool.input_fields == []
    end
  end

  describe "safe_call_for_test/1 - regression: errors no longer crash LiveView" do
    test "returns function result on success" do
      assert {:ok, []} == ToolboxLive.safe_call_for_test(fn -> {:ok, []} end)
    end

    test "catches :noproc exit (registry not running)" do
      result =
        ToolboxLive.safe_call_for_test(fn ->
          exit({:noproc, {GenServer, :call, [NonExistent, :list, 5000]}})
        end)

      assert {:error, :registry_not_running} = result
    end

    test "catches :timeout exit" do
      result =
        ToolboxLive.safe_call_for_test(fn ->
          exit({:timeout, {GenServer, :call, [NonExistent, :list, 5000]}})
        end)

      assert {:error, :registry_timeout} = result
    end

    test "catches ArgumentError" do
      result =
        ToolboxLive.safe_call_for_test(fn ->
          raise ArgumentError, "bad arg"
        end)

      assert {:error, {:exception, "bad arg"}} = result
    end

    test "catches UndefinedFunctionError (module missing)" do
      result =
        ToolboxLive.safe_call_for_test(fn ->
          raise UndefinedFunctionError,
            module: NonExistentModule,
            function: :list_tools,
            arity: 0
        end)

      assert {:error, {:exception, _msg}} = result
    end

    test "catches RuntimeError" do
      result =
        ToolboxLive.safe_call_for_test(fn ->
          raise RuntimeError, "something went wrong"
        end)

      assert {:error, {:exception, "something went wrong"}} = result
    end
  end

  describe "format_error_for_test/1 - regression: all error types produce user messages" do
    test "formats :registry_not_running" do
      msg = ToolboxLive.format_error_for_test(:registry_not_running)
      assert is_binary(msg)
      assert msg =~ "not running"
    end

    test "formats :registry_timeout" do
      msg = ToolboxLive.format_error_for_test(:registry_timeout)
      assert is_binary(msg)
      assert msg =~ "time"
    end

    test "formats exception tuple" do
      msg = ToolboxLive.format_error_for_test({:exception, "module not found"})
      assert is_binary(msg)
      assert msg =~ "module not found"
    end

    test "formats unknown error" do
      msg = ToolboxLive.format_error_for_test(:unknown_thing)
      assert is_binary(msg)
      assert msg =~ "Refresh"
    end
  end
end

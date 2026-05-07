defmodule PrismaticWeb.Osint.ToolboxLiveTest do
  @moduledoc """
  Tests for the OSINT Toolbox LiveView - cards page.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Osint.ToolboxLive)
    end

    test "has format_tools_for_test/1" do
      assert function_exported?(PrismaticWeb.Osint.ToolboxLive, :format_tools_for_test, 1)
    end

    test "has safe_call_for_test/1" do
      assert function_exported?(PrismaticWeb.Osint.ToolboxLive, :safe_call_for_test, 1)
    end
  end

  describe "format_tools" do
    test "formats tool tuples into maps" do
      config = %{
        slug: "test-tool",
        name: "Test Tool",
        description: "Test",
        category: :czech,
        api_style: :search,
        requires_auth: false,
        tags: ["test"],
        input_fields: []
      }

      [tool] = PrismaticWeb.Osint.ToolboxLive.format_tools_for_test([{SomeModule, config}])
      assert tool.slug == "test-tool"
      assert tool.category == :czech
      assert is_boolean(tool.available)
    end

    test "handles missing optional fields" do
      config = %{slug: "minimal", name: "Minimal", category: :global}
      [tool] = PrismaticWeb.Osint.ToolboxLive.format_tools_for_test([{SomeModule, config}])
      assert tool.description == ""
      assert tool.tags == []
    end
  end

  describe "safe_call" do
    test "returns success result" do
      assert {:ok, 42} = PrismaticWeb.Osint.ToolboxLive.safe_call_for_test(fn -> {:ok, 42} end)
    end

    test "catches errors" do
      assert {:error, _} = PrismaticWeb.Osint.ToolboxLive.safe_call_for_test(fn -> raise "boom" end)
    end

    test "catches noproc" do
      assert {:error, :registry_not_running} =
               PrismaticWeb.Osint.ToolboxLive.safe_call_for_test(fn ->
                 GenServer.call(:nonexistent_server, :ping, 5_000)
               end)
    end
  end

  describe "error formatting" do
    test "formats known errors" do
      assert PrismaticWeb.Osint.ToolboxLive.format_error_for_test(:registry_not_running) =~ "not running"
      assert PrismaticWeb.Osint.ToolboxLive.format_error_for_test(:registry_timeout) =~ "time"
    end
  end

  describe "mount/3" do
    test "mounts without crash on public route", %{conn: conn} do
      case live(conn, "/osint/tools") do
        {:ok, _view, html} ->
          assert html =~ "OSINT" or html =~ "Toolbox" or html =~ "Loading"

        {:error, {:redirect, %{to: to}}} ->
          assert is_binary(to)

        {:error, {:live_redirect, %{to: to}}} ->
          assert is_binary(to)
      end
    end
  end
end

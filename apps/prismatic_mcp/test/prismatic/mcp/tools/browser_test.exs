defmodule Prismatic.MCP.Tools.BrowserTest do
  @moduledoc """
  Smoke tests for the `browser.*` MCP tool surface.

  These tests do NOT spin up Chromium. They use a stub driver to verify the
  tool dispatcher, schema list, error envelope, and target translation.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.Tools.Browser

  defmodule StubDriver do
    @behaviour Prismatic.MCP.Tools.Browser.Driver

    @impl true
    def open_session(_opts), do: {:ok, "stub_session_1"}
    @impl true
    def close_session(_sid), do: :ok
    @impl true
    def navigate(_sid, url),
      do: {:ok, %{url: url, title: "stub", timestamp: DateTime.utc_now()}}

    @impl true
    def click(_sid, _target),
      do: {:ok, %{url: "http://stub", title: "after-click", timestamp: DateTime.utc_now()}}

    @impl true
    def fill(_sid, _target, _text),
      do: {:ok, %{url: "http://stub", title: "after-fill", timestamp: DateTime.utc_now()}}

    @impl true
    def screenshot(_sid, _opts), do: {:ok, <<137, 80, 78, 71>>}
    @impl true
    def snapshot(_sid),
      do: {:ok, %{url: "http://stub", title: "snap", timestamp: DateTime.utc_now()}}

    @impl true
    def drain_events(_sid),
      do:
        {:ok,
         %{
           "console" => [],
           "page_errors" => [],
           "failed_responses" => [],
           "request_failures" => []
         }}
  end

  setup do
    prev = Application.get_env(:prismatic_mcp, :browser_driver)
    Application.put_env(:prismatic_mcp, :browser_driver, StubDriver)
    on_exit(fn -> Application.put_env(:prismatic_mcp, :browser_driver, prev) end)
    :ok
  end

  describe "list_tools/0" do
    test "returns the documented browser.* surface" do
      names = Browser.list_tools() |> Enum.map(& &1.name) |> Enum.sort()

      assert names == [
               "browser.click",
               "browser.events.drain",
               "browser.fill",
               "browser.navigate",
               "browser.screenshot",
               "browser.session.close",
               "browser.session.open",
               "browser.snapshot"
             ]
    end

    test "every tool definition has required MCP fields" do
      for tool <- Browser.list_tools() do
        assert is_binary(tool.name)
        assert is_binary(tool.description)
        assert is_map(tool.inputSchema)
        assert tool.inputSchema.type == "object"
      end
    end
  end

  describe "execute_tool/2 happy path" do
    test "browser.session.open returns session_id" do
      assert {:ok, %{"success" => true, "data" => %{"session_id" => sid}}} =
               Browser.execute_tool("browser.session.open", %{"headless" => true})

      assert is_binary(sid)
    end

    test "browser.navigate returns a snapshot" do
      assert {:ok, %{"data" => %{"snapshot" => snap}}} =
               Browser.execute_tool("browser.navigate", %{
                 "session_id" => "stub_session_1",
                 "url" => "http://example.com"
               })

      assert snap["url"] == "http://example.com"
      assert snap["title"] == "stub"
    end

    test "browser.screenshot returns base64 PNG" do
      assert {:ok, %{"data" => %{"png_base64" => b64, "bytes" => n}}} =
               Browser.execute_tool("browser.screenshot", %{
                 "session_id" => "stub_session_1"
               })

      assert is_binary(b64)
      assert n == 4
      assert Base.decode64!(b64) == <<137, 80, 78, 71>>
    end

    test "browser.events.drain returns the four standard buckets" do
      assert {:ok, %{"data" => %{"events" => events}}} =
               Browser.execute_tool("browser.events.drain", %{
                 "session_id" => "stub_session_1"
               })

      assert events["console"] == []
      assert events["page_errors"] == []
      assert events["failed_responses"] == []
      assert events["request_failures"] == []
    end
  end

  describe "execute_tool/2 errors" do
    test "unknown tool name returns INVALID_TOOL" do
      assert {:error, %{"success" => false, "error" => err}} =
               Browser.execute_tool("browser.bogus", %{})

      assert err["code"] == "INVALID_TOOL"
    end

    test "missing required param returns MISSING_PARAM" do
      assert {:error, %{"error" => err}} =
               Browser.execute_tool("browser.session.close", %{})

      assert err["code"] == "MISSING_PARAM"
    end

    test "metadata always present on success and error" do
      assert {:ok, %{"metadata" => meta_ok}} =
               Browser.execute_tool("browser.session.open", %{})

      assert is_float(meta_ok["duration_ms"])
      assert is_binary(meta_ok["timestamp"])

      assert {:error, %{"metadata" => meta_err}} =
               Browser.execute_tool("browser.session.close", %{})

      assert is_float(meta_err["duration_ms"])
    end
  end
end

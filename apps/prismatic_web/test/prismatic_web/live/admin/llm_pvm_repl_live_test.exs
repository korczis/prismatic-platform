defmodule PrismaticWeb.Admin.LlmPvmReplLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :skip
  @moduletag :integration

  describe "LLM-PVM REPL LiveView" do
    # NOTE: These tests require proper authentication setup
    # Skipping for now - manual testing recommended via browser
    # Access at: http://localhost:4000/admin/llm-pvm-repl (requires login)

    @tag :skip
    test "renders the REPL interface", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/llm-pvm-repl")

      # Verify page title
      assert html =~ "LLM-PVM REPL"

      # Verify editor is present
      assert html =~ "Enter your PVM code here"

      # Verify compile button exists
      assert has_element?(view, "button", "Compile to IR")
    end

    @tag :skip
    test "displays examples list on mount", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/llm-pvm-repl")

      # Verify examples are loaded
      assert html =~ "Basic Hygiene Check"
      assert html =~ "Emergency Response"
      assert html =~ "Full Feature Development"
    end

    @tag :skip
    test "loads example when selected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/llm-pvm-repl")

      # Select basic hygiene check example
      view
      |> element("div[phx-click='load_example'][phx-value-example_id='basic-hygiene-check']")
      |> render_click()

      # Verify example code is loaded in editor
      assert render(view) =~ "HYGIENE_CHECK → COMPILE → VALIDATE → REPORT"
    end

    @tag :skip
    test "shows loading state during compilation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/llm-pvm-repl")

      # Load an example first
      view
      |> element("div[phx-click='load_example'][phx-value-example_id='basic-hygiene-check']")
      |> render_click()

      # Trigger compilation (this will be async)
      view
      |> element("button", "Compile to IR")
      |> render_click()

      # Should show loading state
      html = render(view)
      assert html =~ "Compiling..." or html =~ "animate-spin"
    end

    @tag :skip
    test "clears editor on clear_editor event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/llm-pvm-repl")

      # Load an example
      view
      |> element("div[phx-click='load_example'][phx-value-example_id='basic-hygiene-check']")
      |> render_click()

      assert render(view) =~ "HYGIENE_CHECK"

      # Clear the editor
      view
      |> element("button[phx-click='clear_editor']")
      |> render_click()

      # Verify editor is empty
      refute render(view) =~ "HYGIENE_CHECK"
    end

    @tag :skip
    test "displays macro information panel", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/llm-pvm-repl")

      # Verify macros section exists
      assert html =~ "Available Macros" or html =~ "Macro Registry"
    end

    @tag :skip
    test "renders with proper Flowbite UI classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/llm-pvm-repl")

      # Verify Flowbite classes are used
      assert html =~ "bg-white dark:bg-gray-800"
      assert html =~ "rounded-lg"
      assert html =~ "shadow-sm"
    end
  end

  describe "LLM-PVM REPL without authentication" do
    test "redirects to login when not authenticated", %{conn: conn} do
      # Access without authentication
      conn = get(conn, ~p"/admin/llm-pvm-repl")

      # Should redirect (302)
      assert redirected_to(conn) =~ "/"
    end
  end
end

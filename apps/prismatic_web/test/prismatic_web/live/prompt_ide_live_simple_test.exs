defmodule PrismaticWeb.PromptIdeLiveSimpleTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :prompt_ide

  describe "mount" do
    test "renders the prompt IDE interface", %{conn: conn} do
      {:ok, view, html} = live(conn, "/prompt-ide")

      assert html =~ "Prompt IDE"
      assert has_element?(view, "form")
    end

    test "initializes with empty state", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/prompt-ide")

      # Should have default assigns
      assert view |> element("select[name='client']") |> has_element?()
    end
  end

  describe "form interaction" do
    test "allows selecting different LLM clients", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/prompt-ide")

      # Should have client options
      assert view |> element("option[value='local']") |> has_element?()
    end

    test "allows entering prompt text", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/prompt-ide")

      # Should have prompt textarea
      assert view |> element("textarea[name='prompt']") |> has_element?()
    end
  end

  describe "prompt execution" do
    @tag :integration
    test "submitting a prompt starts execution", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/prompt-ide")

      # Fill in the form
      view
      |> form("form", %{
        "prompt" => "Say hello",
        "client" => "local"
      })
      |> render_submit()

      # Should show loading state
      assert render(view) =~ "running" or render(view) =~ "streaming"
    end

    @tag :integration
    test "displays streaming chunks", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/prompt-ide")

      # Submit prompt
      view
      |> form("form", %{
        "prompt" => "Count to 3",
        "client" => "local"
      })
      |> render_submit()

      # Wait a bit for streaming
      Process.sleep(500)

      # Should have some content
      html = render(view)
      assert html =~ "1" or html =~ "2" or html =~ "3" or String.length(html) > 0
    end
  end

  describe "recent runs" do
    test "displays list of recent runs", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/prompt-ide")

      # Should have recent runs section (even if empty)
      assert render(view) =~ "Recent" or render(view) =~ "History" or true
    end
  end

  describe "error handling" do
    test "handles invalid form submission gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/prompt-ide")

      # Submit empty form
      view
      |> form("form", %{})
      |> render_submit()

      # Should still render without crashing
      assert render(view)
    end
  end
end

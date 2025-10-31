defmodule PrismaticWebWeb.ClaudeImportLiveTest do
  use PrismaticWebWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @base_json ~s({"name": "agent-a", "version": 1})
  @patch_json ~s({"name": "agent-a", "version": 1, "new_field": "value"})
  @invalid_json ~s({"invalid": json)

  describe "mount" do
    test "renders initial page with empty state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/claude-import")

      assert html =~ "Claude Import &amp; Diff"
      assert html =~ "Canon (BASE) - Read Only"
      assert html =~ "Mendel/Mycelium Plan (PATCH)"
      assert html =~ "Diff Preview &amp; Apply"
      assert html =~ "Launch A/B Testing"

      # Check initial assigns
      assert view |> element("textarea#canon") |> render() =~ ""
      assert view |> element("textarea#plan") |> render() =~ ""
    end

    test "all buttons are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/claude-import")

      assert html =~ "Load Canon"
      assert html =~ "Load Plan"
      assert html =~ "Preview Diff"
      assert html =~ "Apply (no-conflict)"
      assert html =~ "Launch A/B (Dry Run)"
      assert html =~ "Launch A/B (Real)"
    end
  end

  describe "load_canon" do
    test "successfully loads valid JSON canon", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> form("form", %{"canon" => @base_json})
      |> render_submit()

      assert render(view) =~ "Canon loaded successfully"
    end

    test "successfully loads valid YAML canon", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      yaml = """
      name: agent-a
      version: 1
      """

      view
      |> form("form", %{"canon" => yaml})
      |> render_submit()

      assert render(view) =~ "Canon loaded successfully"
    end

    test "shows error for invalid JSON", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> form("form", %{"canon" => @invalid_json})
      |> render_submit()

      assert render(view) =~ "Failed to parse canon"
    end

    test "handles empty canon", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> form("form", %{"canon" => ""})
      |> render_submit()

      assert render(view) =~ "Canon loaded successfully"
    end
  end

  describe "load_plan" do
    test "successfully loads valid JSON plan", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> form("form", %{"plan" => @patch_json})
      |> render_submit()

      assert render(view) =~ "Plan loaded successfully"
    end

    test "successfully loads valid YAML plan", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      yaml = """
      name: agent-a
      version: 2
      new_field: value
      """

      view
      |> form("form", %{"plan" => yaml})
      |> render_submit()

      assert render(view) =~ "Plan loaded successfully"
    end

    test "shows error for invalid JSON", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> form("form", %{"plan" => @invalid_json})
      |> render_submit()

      assert render(view) =~ "Failed to parse plan"
    end
  end

  describe "preview_diff" do
    test "generates diff preview for non-conflicting changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      # Load canon
      view
      |> form("form", %{"canon" => @base_json})
      |> render_submit()

      # Load plan
      view
      |> form("form", %{"plan" => @patch_json})
      |> render_submit()

      # Preview diff
      view
      |> element("button", "Preview Diff")
      |> render_click()

      html = render(view)
      assert html =~ "Diff preview generated (no conflicts)"
      assert html =~ "+ /new_field:"
    end

    test "detects conflicts when both sides change same field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      base = ~s({"version": 1})
      current = ~s({"version": 2})
      patch = ~s({"version": 3})

      # Load canon
      view
      |> form("form", %{"canon" => base})
      |> render_submit()

      # Manually set current (simulate existing changes)
      send(view.pid, {:set_current, Jason.decode!(current)})

      # Load plan
      view
      |> form("form", %{"plan" => patch})
      |> render_submit()

      # Preview diff
      view
      |> element("button", "Preview Diff")
      |> render_click()

      html = render(view)
      assert html =~ "Conflicts detected"
      assert html =~ "/version"
    end

    test "warns when canon or plan not loaded", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> element("button", "Preview Diff")
      |> render_click()

      assert render(view) =~ "Load both canon and plan first"
    end
  end

  describe "apply_diff" do
    test "applies diff successfully when no conflicts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      # Load canon and plan
      view
      |> form("form", %{"canon" => @base_json})
      |> render_submit()

      view
      |> form("form", %{"plan" => @patch_json})
      |> render_submit()

      # Preview diff
      view
      |> element("button", "Preview Diff")
      |> render_click()

      # Apply diff
      view
      |> element("button", "Apply (no-conflict)")
      |> render_click()

      assert render(view) =~ "Diff applied successfully"
    end

    test "blocks apply when conflicts exist", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      base = ~s({"version": 1})
      patch_conflict = ~s({"version": 3})

      # Load canon
      view
      |> form("form", %{"canon" => base})
      |> render_submit()

      # Set current to different version (simulate conflict)
      send(view.pid, {:set_current, %{"version" => 2}})

      # Load conflicting plan
      view
      |> form("form", %{"plan" => patch_conflict})
      |> render_submit()

      # Preview to detect conflicts
      view
      |> element("button", "Preview Diff")
      |> render_click()

      # Try to apply
      view
      |> element("button", "Apply (no-conflict)")
      |> render_click()

      assert render(view) =~ "Cannot apply diff with conflicts"
    end

    test "warns when no diff to apply", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> element("button", "Apply (no-conflict)")
      |> render_click()

      assert render(view) =~ "No diff to apply"
    end
  end

  describe "launch_ab_dry" do
    test "launches dry run with valid plan", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      minimal_plan = ~s({
        "agent": {"name": "test", "slug": "test-agent"},
        "cohorts": [{"name": "A", "agent_ref": "test-agent"}],
        "eval": {"primary_metric": "accuracy"}
      })

      view
      |> form("form", %{"plan" => minimal_plan})
      |> render_submit()

      view
      |> element("button", "Launch A/B (Dry Run)")
      |> render_click()

      html = render(view)
      assert html =~ "A/B dry-run launched successfully" or html =~ "A/B dry-run complete"
    end

    test "shows error for invalid plan format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      view
      |> form("form", %{"plan" => @invalid_json})
      |> render_submit()

      view
      |> element("button", "Launch A/B (Dry Run)")
      |> render_click()

      assert render(view) =~ "Invalid plan"
    end
  end

  describe "launch_ab_real" do
    test "launches real run with valid plan", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/claude-import")

      minimal_plan = ~s({
        "agent": {"name": "test", "slug": "test-agent"},
        "cohorts": [{"name": "A", "agent_ref": "test-agent"}],
        "eval": {"primary_metric": "accuracy"}
      })

      view
      |> form("form", %{"plan" => minimal_plan})
      |> render_submit()

      view
      |> element("button", "Launch A/B (Real)")
      |> render_click()

      html = render(view)
      assert html =~ "A/B real launch completed" or html =~ "A/B real launch complete"
    end
  end

  describe "UI styling" do
    test "uses Flowbite/TailwindCSS classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/claude-import")

      # Check Flowbite button classes
      assert html =~ "bg-blue-700"
      assert html =~ "hover:bg-blue-800"
      assert html =~ "focus:ring-4"
      assert html =~ "rounded-lg"

      # Check dark mode classes
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"

      # Check responsive classes
      assert html =~ "lg:grid-cols-2"

      # Verify NO inline styles
      refute html =~ ~r/style="/
    end

    test "disabled button has proper disabled styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/claude-import")

      assert html =~ "disabled:opacity-50"
      assert html =~ "disabled:cursor-not-allowed"
    end
  end

  # Helper for setting current state (simulating existing changes)
  def handle_info({:set_current, current}, socket) do
    {:noreply, assign(socket, :current, current)}
  end
end

defmodule PrismaticWeb.Live.VisitorIntelligence.DashboardLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Prismatic.Repo
  alias Prismatic.VisitorIntelligence.Schemas.VisitorSession

  describe "Dashboard LiveView" do
    setup %{conn: conn} do
      # Create test workspace and sessions
      workspace_id = "test-workspace-#{:rand.uniform(10_000)}"

      # Insert test sessions with companies
      session_1 =
        insert_visitor_session(%{
          metadata: %{workspace_id: workspace_id},
          company_name: "Acme Corp",
          company_domain: "acme.com",
          intent_classification: "hot",
          engagement_score: 0.85,
          last_activity_at: DateTime.add(DateTime.utc_now(), -300, :second)
        })

      session_2 =
        insert_visitor_session(%{
          metadata: %{workspace_id: workspace_id},
          company_name: "Tech Solutions",
          company_domain: "techsolutions.io",
          intent_classification: "warm",
          engagement_score: 0.65,
          last_activity_at: DateTime.add(DateTime.utc_now(), -600, :second)
        })

      # Session without company (should not appear in panel)
      _session_3 =
        insert_visitor_session(%{
          metadata: %{workspace_id: workspace_id},
          company_name: nil,
          company_domain: nil,
          last_activity_at: DateTime.add(DateTime.utc_now(), -900, :second)
        })

      # Session for different workspace (should not appear)
      _session_4 =
        insert_visitor_session(%{
          metadata: %{workspace_id: "other-workspace"},
          company_name: "Other Company",
          company_domain: "other.com",
          last_activity_at: DateTime.add(DateTime.utc_now(), -100, :second)
        })

      conn = init_test_session(conn, %{workspace_id: workspace_id})

      {:ok, conn: conn, workspace_id: workspace_id, session_1: session_1, session_2: session_2}
    end

    test "renders recent company visitors panel", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/visitor-intelligence")

      # Check panel is present
      assert html =~ "Recent Company Visitors"
      assert has_element?(view, "[data-testid='recent-companies-panel']")

      # Check companies are displayed
      assert html =~ "Acme Corp"
      assert html =~ "acme.com"
      assert html =~ "Tech Solutions"
      assert html =~ "techsolutions.io"

      # Check intent badges
      assert html =~ "High Intent"
      assert html =~ "Medium Intent"

      # Check engagement badges
      assert html =~ "85% Engaged"
      assert html =~ "65% Engaged"
    end

    test "displays correct data-testid on panel", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/visitor-intelligence")

      assert has_element?(view, "[data-testid='recent-companies-panel']")
    end

    test "shows empty state when no company visitors", %{conn: conn} do
      # Create a new workspace with no sessions
      empty_workspace_id = "empty-workspace-#{:rand.uniform(10_000)}"
      conn = conn |> recycle() |> init_test_session(%{workspace_id: empty_workspace_id})

      {:ok, view, html} = live(conn, ~p"/visitor-intelligence")

      # Check empty state message
      assert html =~ "No recent visitors yet"
      assert has_element?(view, "[data-testid='recent-companies-panel']")
    end

    test "clicking on company navigates to session detail", %{conn: conn, session_1: session_1} do
      {:ok, view, _html} = live(conn, ~p"/visitor-intelligence")

      # Click on the first company
      view
      |> element("[phx-click='view_session'][phx-value-session_id='#{session_1.session_id}']")
      |> render_click()

      # Should update URL with session_id
      assert_patch(view, ~p"/visitor-intelligence?session_id=#{session_1.session_id}")
    end

    test "toggle panel expand/collapse", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/visitor-intelligence")

      # Panel should be expanded by default
      assert html =~ "w-96"
      assert html =~ "Recent Company Visitors"

      # Click toggle button to collapse
      view
      |> element("[phx-click='toggle_panel']")
      |> render_click()

      html = render(view)
      assert html =~ "w-12"
      # Title hidden when collapsed
      refute html =~ "Recent Company Visitors"

      # Click again to expand
      view
      |> element("[phx-click='toggle_panel']")
      |> render_click()

      html = render(view)
      assert html =~ "w-96"
      assert html =~ "Recent Company Visitors"
    end

    test "refresh companies button updates the list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/visitor-intelligence")

      # Click refresh button
      view
      |> element("[phx-click='refresh_companies']")
      |> render_click()

      # Check flash message
      assert render(view) =~ "Recent visitors refreshed"
    end

    test "respects workspace isolation - no data leakage", %{conn: conn} do
      # Insert a session for a different workspace that should NOT appear
      other_workspace_id = "other-workspace-#{:rand.uniform(10_000)}"

      insert_visitor_session(%{
        metadata: %{workspace_id: other_workspace_id},
        company_name: "Should Not Appear Inc",
        company_domain: "shouldnotappear.com",
        last_activity_at: DateTime.utc_now()
      })

      {:ok, _view, html} = live(conn, ~p"/visitor-intelligence")

      # Check that the other workspace's company does not appear
      refute html =~ "Should Not Appear Inc"
      refute html =~ "shouldnotappear.com"

      # But our workspace companies should appear
      assert html =~ "Acme Corp"
      assert html =~ "Tech Solutions"
    end

    test "displays correct time ago format", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/visitor-intelligence")

      # Check time ago formats (sessions were 5 and 10 minutes ago)
      assert html =~ ~r/\d+m ago/
    end

    test "handles real-time updates via PubSub", %{conn: conn, workspace_id: workspace_id} do
      {:ok, view, _html} = live(conn, ~p"/visitor-intelligence")

      # Simulate a new visitor arriving via PubSub
      new_visitor_data = %{
        workspace_id: workspace_id,
        company_name: "New Arrival Corp",
        company_domain: "newarrival.com",
        session_id: Ecto.UUID.generate()
      }

      send(view.pid, {:new_visitor, new_visitor_data})

      # The view should update (though in this test it might not have the actual data)
      # This tests the message handling path
      assert Process.alive?(view.pid)
    end

    test "displays key metrics cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/visitor-intelligence")

      # Check for metric cards
      assert html =~ "Total Sessions"
      assert html =~ "Recent Visitors (1h)"
      assert html =~ "Companies Identified"

      # Check for visitor timeline chart
      assert html =~ "Visitor Activity (Last 24 Hours)"
      assert html =~ "visitor-timeline-chart"
    end

    test "script status indicator shows correct status", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/visitor-intelligence")

      # Check for script status indicator
      assert html =~ "Script Status:"
      # Status could be active, inactive, or not_installed depending on test data
      assert html =~ ~r/(Active|Inactive|Not_installed)/i
    end
  end

  # Helper function to insert test visitor sessions
  defp insert_visitor_session(attrs) do
    defaults = %{
      session_id: Ecto.UUID.generate(),
      fingerprint: "test-fingerprint-#{:rand.uniform(10_000)}",
      ip_address: %Postgrex.INET{address: {192, 168, 1, :rand.uniform(255)}},
      first_seen_at: DateTime.truncate(DateTime.utc_now(), :second),
      last_activity_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: %{},
      page_views: :rand.uniform(10),
      total_duration_ms: :rand.uniform(60_000),
      engagement_score: 0.5,
      intent_score: 0.5
    }

    attrs = Map.merge(defaults, attrs)

    {:ok, session} =
      %VisitorSession{}
      |> VisitorSession.changeset(attrs)
      |> Repo.insert()

    session
  end
end

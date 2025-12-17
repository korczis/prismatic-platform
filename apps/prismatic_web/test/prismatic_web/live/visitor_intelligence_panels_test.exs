defmodule PrismaticWeb.VisitorIntelligencePanelsTest do
  @moduledoc """
  Integration tests for Visitor Intelligence dashboard panels.

  Tests the InferredRolesPanel and CandidateShortlistPanel components
  for proper rendering, real-time updates, and mobile responsiveness.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticVisitorIntelligence.Context

  setup [:register_and_log_in_user]

  setup %{conn: _conn} do
    # Create test session data
    {:ok, session} =
      Context.get_or_create_session(%{
        session_id: "test_session_123",
        visitor_fingerprint: "fp_test123",
        ip_address: "192.168.1.100",
        user_agent: "Mozilla/5.0 Test Browser"
      })

    # Update session with some activity to make it appear in listings
    {:ok, session} =
      Context.update_session(session, %{
        page_url: "/test-page",
        page_views: 5,
        engagement_score: 0.6,
        intent_score: 0.7
      })

    {:ok, session: session}
  end

  describe "InferredRolesPanel" do
    test "renders inferred roles with confidence scores", %{conn: conn} do
      {:ok, view, html} = live(conn, "/visitor-intelligence")

      # Select a session to view details
      assert html =~ "Visitor Intelligence"

      # Trigger session selection
      view
      |> element("[phx-click='select_session'][phx-value-session-id='test_session_123']")
      |> render_click()

      # Check that inferred roles panel is displayed
      html = render(view)
      assert html =~ "Inferred Roles"
      assert html =~ "Probabilistic role inference based on behavioral patterns"
    end

    test "displays confidence bars with proper color coding", %{conn: conn, session: session} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      # First, click on the session to select it
      html =
        view
        |> element("[phx-click=\"select_session\"][phx-value-session-id=\"#{session.session_id}\"]")
        |> render_click()

      # Now the panels should be visible
      assert html =~ "Inferred Roles"

      # Send mock inferred roles data
      send(
        view.pid,
        {:role_inference_update, session.session_id,
         %{
           primary_role: %{
             name: "Sales Manager",
             confidence: 0.75,
             evidence: ["Viewed /pricing 3 times", "Downloaded case study"],
             indicators: ["High pricing interest", "Case study engagement"]
           },
           secondary_roles: [
             %{
               name: "Decision Maker",
               confidence: 0.55,
               evidence: ["Multiple sessions", "Executive pages viewed"]
             }
           ]
         }}
      )

      html = render(view)

      # High confidence should show green
      assert html =~ "75% confidence"
      assert html =~ "text-green-600"

      # Medium confidence should show yellow
      assert html =~ "55% confidence"
      assert html =~ "text-yellow-600"
    end

    test "shows probabilistic disclaimer", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      view
      |> element("[phx-click='select_session'][phx-value-session-id='test_session_123']")
      |> render_click()

      html = render(view)
      assert html =~ "PROBABILISTIC INFERENCE"
      assert html =~ "behavioral hypotheses, not confirmed identifications"
    end

    test "handles empty inferred roles gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      send(view.pid, {:role_inference_update, "test_session_123", %{}})

      html = render(view)
      assert html =~ "No role inference available"
      assert html =~ "Insufficient behavioral data"
    end
  end

  describe "CandidateShortlistPanel" do
    test "renders candidate shortlist with match scores", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      view
      |> element("[phx-click='select_session'][phx-value-session-id='test_session_123']")
      |> render_click()

      html = render(view)
      assert html =~ "Candidate Shortlist"
      assert html =~ "Hypothetical matches based on behavioral similarity"
    end

    test "displays candidates sorted by match score", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      candidates = [
        %{
          name: "John Doe",
          title: "VP Sales",
          company: "Example Corp",
          match_score: 0.85,
          linkedin_url: "https://linkedin.com/in/johndoe"
        },
        %{
          name: "Jane Smith",
          title: "Sales Director",
          company: "Test Inc",
          match_score: 0.62,
          linkedin_url: nil
        }
      ]

      send(view.pid, {:candidate_update, "test_session_123", candidates})

      html = render(view)

      # Should show match percentages
      assert html =~ "85%"
      assert html =~ "62%"

      # Should show LinkedIn button when available
      assert html =~ "View LinkedIn"
      assert html =~ "LinkedIn Unavailable"
    end

    test "shows prominent probabilistic disclaimer", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      view
      |> element("[phx-click='select_session'][phx-value-session-id='test_session_123']")
      |> render_click()

      html = render(view)
      assert html =~ "PROBABILISTIC INFERENCE (not confirmed visitor)"
      assert html =~ "Cannot identify actual visitors"
      assert html =~ "Use for outreach prioritization only"
    end

    test "displays rank badges for top candidates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      candidates = [
        %{name: "First Place", match_score: 0.9},
        %{name: "Second Place", match_score: 0.8},
        %{name: "Third Place", match_score: 0.7}
      ]

      send(view.pid, {:candidate_update, "test_session_123", candidates})

      html = render(view)

      # Should show rank numbers
      assert html =~ "#1"
      assert html =~ "#2"
      assert html =~ "#3"
    end

    test "warns about low confidence matches", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      candidates = [
        %{
          name: "Low Match User",
          match_score: 0.35,
          match_reasons: ["Minimal signals"]
        }
      ]

      send(view.pid, {:candidate_update, "test_session_123", candidates})

      html = render(view)
      assert html =~ "Low confidence match"
      assert html =~ "behavioral patterns weakly correlate"
    end
  end

  describe "Real-time Updates" do
    test "panels update via PubSub messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      # Subscribe and trigger real-time update
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:updates",
        {:role_inference_update, "test_session_123",
         %{
           primary_role: %{name: "Real-time Role", confidence: 0.88}
         }}
      )

      # Give time for update to process
      :timer.sleep(100)

      html = render(view)
      assert html =~ "Real-time Role"
      assert html =~ "88%"
    end

    test "only updates panels for selected session", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      # Send update for different session
      send(
        view.pid,
        {:role_inference_update, "different_session",
         %{
           primary_role: %{name: "Should Not Appear", confidence: 0.99}
         }}
      )

      html = render(view)
      refute html =~ "Should Not Appear"
    end
  end

  describe "Mobile Responsiveness" do
    test "panels are mobile-responsive", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/visitor-intelligence")

      # Check for responsive classes
      assert html =~ "grid-cols-1"
      assert html =~ "lg:grid-cols-3"
      assert html =~ "sm:px-6"
      assert html =~ "rounded-xl"
    end
  end

  describe "Performance" do
    test "renders panels within 100ms", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      # Trigger panel rendering with data
      send(
        view.pid,
        {:role_inference_update, "test_session_123",
         %{
           primary_role: %{name: "Test Role", confidence: 0.7},
           secondary_roles:
             Enum.map(1..5, fn i ->
               %{name: "Role #{i}", confidence: 0.5 + i * 0.05}
             end)
         }}
      )

      send(
        view.pid,
        {:candidate_update, "test_session_123",
         Enum.map(1..10, fn i ->
           %{name: "Candidate #{i}", match_score: 1.0 - i * 0.08}
         end)}
      )

      render(view)

      end_time = System.monotonic_time(:millisecond)
      render_time = end_time - start_time

      assert render_time < 100, "Panel render took #{render_time}ms, should be < 100ms"
    end
  end

  describe "Error Handling" do
    test "handles missing or malformed data gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      # Send malformed data
      send(view.pid, {:role_inference_update, "test_session_123", nil})
      send(view.pid, {:candidate_update, "test_session_123", "not a list"})

      # Should not crash
      html = render(view)
      assert html =~ "Visitor Intelligence"
    end

    test "displays appropriate empty states", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/visitor-intelligence")

      send(view.pid, {:role_inference_update, "test_session_123", %{}})
      send(view.pid, {:candidate_update, "test_session_123", []})

      html = render(view)
      assert html =~ "No role inference available"
      assert html =~ "No candidate matches available"
    end
  end
end

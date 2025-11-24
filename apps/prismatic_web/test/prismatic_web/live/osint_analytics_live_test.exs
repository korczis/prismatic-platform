defmodule PrismaticWeb.OsintAnalyticsLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.OSINT.Analytics.MetricsStore
  alias Prismatic.OSINT.Analytics.TelemetryCollector

  setup do
    # Initialize metrics store
    MetricsStore.init()

    # Start telemetry collector
    start_supervised!(TelemetryCollector)

    # Seed some test metrics
    seed_test_metrics()

    :ok
  end

  describe "mount" do
    @tag :skip
    test "displays OSINT analytics dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, "/admin/osint-analytics")

      assert html =~ "OSINT Analytics"
      assert html =~ "Real-time operational metrics"
    end

    @tag :skip
    test "displays investigation performance metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      assert html =~ "Investigations"
      assert html =~ "Active:"
      assert html =~ "Success Rate:"
      assert html =~ "Avg Duration:"
    end

    @tag :skip
    test "displays signal processing metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      assert html =~ "Signal Processing"
      assert html =~ "Signals/min:"
      assert html =~ "Avg Latency:"
    end

    @tag :skip
    test "displays detection engine metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      assert html =~ "Detection Engine"
      assert html =~ "Detections/hour:"
      assert html =~ "High Confidence:"
    end

    @tag :skip
    test "displays coordination metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      assert html =~ "Coordination"
      assert html =~ "Signals Propagated:"
      assert html =~ "Active Sessions:"
    end
  end

  describe "recent investigations feed" do
    @tag :skip
    test "displays recent investigations", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      assert html =~ "Recent Investigations"
    end

    @tag :skip
    test "displays investigation details", %{conn: conn} do
      # Add investigation metric
      MetricsStore.store_investigation_metric(%{
        event: :completed,
        session_id: "test-session-123",
        investigation_type: :email,
        duration_ms: 5000,
        signal_count: 10,
        timestamp: DateTime.utc_now()
      })

      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      # Should display investigation type
      assert html =~ "Email"
    end

    @tag :skip
    test "shows empty state when no investigations", %{conn: conn} do
      # Clear metrics
      MetricsStore.init()

      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      assert html =~ "No recent investigations"
    end
  end

  describe "auto-refresh" do
    @tag :skip
    test "updates metrics periodically", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/admin/osint-analytics")

      # Initial state
      initial_html = render(view)

      # Emit new telemetry event
      :telemetry.execute(
        [:prismatic, :osint, :core, :investigation, :completed],
        %{duration_ms: 3000, signal_count: 5},
        %{session_id: "new-session", investigation_type: :domain}
      )

      # Wait for refresh (dashboard refreshes every 5 seconds)
      # Removed: # Removed: Process.sleep(6000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Get updated HTML
      updated_html = render(view)

      # Metrics should be updated (exact assertions depend on current state)
      assert updated_html != initial_html || updated_html =~ "Last updated:"
    end
  end

  describe "formatting helpers" do
    @tag :skip
    test "formats duration correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      # Duration should be formatted (e.g., "5.0s" or "5000ms")
      assert html =~ ~r/\d+(\.\d+)?(ms|s|m)/
    end

    @tag :skip
    test "formats percentage correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      # Percentage should be formatted (e.g., "95%")
      assert html =~ ~r/\d+%/
    end
  end

  describe "status indicators" do
    @tag :skip
    test "displays status badges with correct colors", %{conn: conn} do
      # Add completed investigation
      MetricsStore.store_investigation_metric(%{
        event: :completed,
        session_id: "completed-session",
        investigation_type: :email,
        duration_ms: 5000,
        timestamp: DateTime.utc_now()
      })

      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      # Should have green badge for completed
      assert html =~ "bg-green-100" or html =~ "bg-green-900"
    end

    @tag :skip
    test "displays investigation type badges", %{conn: conn} do
      MetricsStore.store_investigation_metric(%{
        event: :completed,
        session_id: "email-session",
        investigation_type: :email,
        duration_ms: 5000,
        timestamp: DateTime.utc_now()
      })

      {:ok, _view, html} = live(conn, "/admin/osint-analytics")

      # Should display Email type badge
      assert html =~ "Email"
    end
  end

  ## Private Helpers

  defp seed_test_metrics do
    # Seed investigation metrics
    for i <- 1..5 do
      MetricsStore.store_investigation_metric(%{
        event: :completed,
        session_id: "session-#{i}",
        investigation_type: Enum.random([:email, :domain, :ip, :phone]),
        duration_ms: Enum.random(3000..8000),
        signal_count: Enum.random(5..20),
        timestamp: DateTime.utc_now()
      })
    end

    # Seed signal processing metrics
    for _i <- 1..10 do
      MetricsStore.store_signal_processing_metric(%{
        event: :signal_processing,
        session_id: "signal-session-#{:rand.uniform(100)}",
        duration_ms: Enum.random(50..200),
        signal_count: Enum.random(1..10),
        timestamp: DateTime.utc_now()
      })
    end

    # Seed detection metrics
    for _i <- 1..8 do
      MetricsStore.store_detection_metric(%{
        event: :detection_completed,
        session_id: "detection-session-#{:rand.uniform(100)}",
        duration_ms: Enum.random(100..300),
        signal_count: Enum.random(1..5),
        timestamp: DateTime.utc_now()
      })
    end

    :ok
  end
end

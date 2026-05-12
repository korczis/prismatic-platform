defmodule PrismaticWeb.Dashboards.OrchestrateLiveTest do
  @moduledoc """
  Phase 2 pilot smoke + render coverage for /dashboards/orchestrate.

  Verifies skeleton mount, KPI strip, execution DAG, latency panel,
  and audit trail integration without requiring a full backend.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.Orchestration.Dashboard.MetricsCollector

  @route "/hub/dashboards/orchestrate"

  setup %{conn: conn} do
    if :ets.whereis(:orchestrate_dashboard_metrics) != :undefined do
      :ets.delete_all_objects(:orchestrate_dashboard_metrics)
    end

    {:ok, conn: conn}
  end

  describe "mount" do
    test "renders skeleton without MetricsCollector started", %{conn: conn} do
      {:ok, _view, html} = live(conn, @route)

      assert html =~ "/ORCHESTRATE"
      assert html =~ "Universal Task Routing"
      assert html =~ "Total Today"
      assert html =~ "Success Rate"
      assert html =~ "Execution DAG"
      assert html =~ "Active Missions"
      assert html =~ "Orchestration Latency"
      assert html =~ "Audit Trail"
    end

    test "shows 6 KPI cards in skeleton state", %{conn: conn} do
      {:ok, _view, html} = live(conn, @route)

      for label <- [
            "Total Today",
            "Success Rate",
            "Avg Duration",
            "Active Agents",
            "Time Saved",
            "Convergence"
          ] do
        assert html =~ label
      end
    end

    test "shows 4 latency percentile boxes", %{conn: conn} do
      {:ok, _view, html} = live(conn, @route)

      assert html =~ ">P50<"
      assert html =~ ">P95<"
      assert html =~ ">P99<"
      assert html =~ ">Max<"
    end

    test "shows 5 default pipeline steps in pending state", %{conn: conn} do
      {:ok, _view, html} = live(conn, @route)

      for label <- ["Analyze", "Plan", "Execute", "Validate", "Deploy"] do
        assert html =~ label
      end
    end

    test "renders 'no active missions' placeholder in skeleton", %{conn: conn} do
      {:ok, _view, html} = live(conn, @route)
      assert html =~ "No active missions"
    end
  end

  describe "with MetricsCollector populated" do
    setup do
      {:ok, _pid} = MetricsCollector.start_link([])

      for {duration, status} <- [
            {120, :completed},
            {85, :completed},
            {340, :completed},
            {210, :failed}
          ] do
        MetricsCollector.record_sample(duration, status)
      end

      # Force the GenServer to process the casts before we assert on state
      _ = :sys.get_state(MetricsCollector)

      on_exit(fn ->
        if :ets.whereis(:orchestrate_dashboard_metrics) != :undefined do
          :ets.delete_all_objects(:orchestrate_dashboard_metrics)
        end
      end)

      :ok
    end

    test "KPI cards reflect recorded samples on refresh", %{conn: conn} do
      {:ok, view, _html} = live(conn, @route)
      send(view.pid, :refresh)
      html = render(view)

      assert html =~ "4"
      assert html =~ "75.0%"
    end

    test "latency boxes show percentile values", %{conn: conn} do
      {:ok, view, _html} = live(conn, @route)
      send(view.pid, :refresh)
      html = render(view)

      assert html =~ ~r/\d+ms/
    end
  end

  describe "audit trail stream" do
    test "stream_insert from handle_info pushes event into DOM", %{conn: conn} do
      {:ok, view, _html} = live(conn, @route)

      event = %{
        ts: DateTime.utc_now(),
        event: :test_event,
        detail: "synthetic audit entry",
        status: :info
      }

      send(view.pid, {:orchestrate_audit, event})
      html = render(view)

      assert html =~ "synthetic audit entry"
      assert html =~ "test_event"
    end
  end
end

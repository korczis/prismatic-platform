defmodule PrismaticPlatform.E2E.Integration.StorageWebIntegrationTest do
  @moduledoc """
  Cross-Domain Integration E2E Tests: Storage + Web Dashboard Integration

  Tests the integration between Storage layer and Web dashboard components,
  validating real-time data synchronization and multi-adapter operations.

  ## Test Coverage (5 tests)

  1. Real-time data updates via PubSub to dashboard
  2. Multi-adapter storage operations with dashboard refresh
  3. Batch operations reflected in dashboard metrics
  4. Storage health monitoring in admin dashboard
  5. Cache invalidation and dashboard state consistency

  ## Integration Points Tested

  - Storage.Adapter -> Web.PubSub event propagation
  - Storage.Metrics -> Dashboard.MetricsLive data binding
  - Storage.Health -> Dashboard.HealthMonitor status updates
  - ETS/Ecto/Meilisearch adapter coordination
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :integration
  @moduletag :storage_web
  @moduletag timeout: 120_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Storage + Web Integration Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :liveview
  test "real-time data updates via PubSub to dashboard", %{session: session} do
    # Navigate to storage dashboard
    session
    |> visit("/admin/storage")
    |> wait_for(css("[data-phx-main]"), timeout: 5000)
    |> assert_has(css(".storage-dashboard"))
    |> assert_has(css(".storage-metrics"))

    # Capture initial metrics
    initial_ops = session
      |> find(css(".metric-total-operations"))
      |> Wallaby.Element.text()
      |> String.to_integer()

    # Trigger storage operation via API (simulated)
    session
    |> visit("/admin/storage/test-write")
    |> fill_in(css("#test-key"), with: "integration-test-key")
    |> fill_in(css("#test-value"), with: "integration-test-value")
    |> click_button("Write to Storage")
    |> assert_flash(:success, "Data written successfully")

    # Return to dashboard and verify real-time update
    session
    |> visit("/admin/storage")
    |> wait_for(css(".metrics-updated"), timeout: 5000)

    new_ops = session
      |> find(css(".metric-total-operations"))
      |> Wallaby.Element.text()
      |> String.to_integer()

    assert new_ops > initial_ops, "Operations count should increase after write"

    # Verify LiveView received PubSub update
    session
    |> assert_has(css(".last-operation", text: "put"))
    |> assert_has(css(".last-operation-key", text: "integration-test-key"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "multi-adapter storage operations with dashboard refresh", %{session: session} do
    # Navigate to multi-adapter test page
    session
    |> visit("/admin/storage/adapters")
    |> assert_has(css(".adapter-list"))
    |> assert_has(css(".adapter-ets"))
    |> assert_has(css(".adapter-ecto"))
    |> assert_has(css(".adapter-meilisearch"))

    # Write to ETS adapter
    session
    |> click(css(".adapter-ets .write-test"))
    |> fill_in(css("#ets-key"), with: "ets-test-key")
    |> fill_in(css("#ets-value"), with: "ets-test-value")
    |> click_button("Write to ETS")
    |> assert_flash(:success, "ETS write successful")
    |> assert_has(css(".adapter-ets .ops-count", text: "1"))

    # Write to Ecto adapter
    session
    |> click(css(".adapter-ecto .write-test"))
    |> fill_in(css("#ecto-key"), with: "ecto-test-key")
    |> fill_in(css("#ecto-value"), with: "ecto-test-value")
    |> click_button("Write to Ecto")
    |> assert_flash(:success, "Ecto write successful")
    |> assert_has(css(".adapter-ecto .ops-count", text: "1"))

    # Verify cross-adapter read
    session
    |> click(link("Cross-Adapter Query"))
    |> fill_in(css("#query-key"), with: "test-key")
    |> click_button("Query All Adapters")
    |> wait_for(css(".query-results"), timeout: 5000)
    |> assert_has(css(".result-ets", text: "ets-test-value"))
    |> assert_has(css(".result-ecto", text: "ecto-test-value"))

    # Verify aggregated metrics in dashboard
    session
    |> visit("/admin/storage")
    |> assert_has(css(".total-adapters", text: "3"))
    |> assert_has(css(".adapter-health.healthy", count: 3))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  test "batch operations reflected in dashboard metrics", %{session: session} do
    # Navigate to batch operations page
    session
    |> visit("/admin/storage/batch")
    |> assert_has(css(".batch-operations"))

    # Capture initial metrics
    session
    |> visit("/admin/storage")

    initial_ops = get_total_operations(session)

    # Execute batch write operation
    session
    |> visit("/admin/storage/batch")
    |> fill_in(css("#batch-count"), with: "100")
    |> fill_in(css("#batch-prefix"), with: "batch-test")
    |> click_button("Execute Batch Write")
    |> wait_for(css(".batch-progress"), timeout: 5000)
    |> wait_for(css(".batch-complete"), timeout: 30_000)
    |> assert_has(css(".batch-status", text: "100/100 completed"))

    # Verify dashboard metrics updated
    session
    |> visit("/admin/storage")
    |> wait_for(css(".metrics-updated"), timeout: 5000)

    final_ops = get_total_operations(session)

    assert final_ops >= initial_ops + 100,
           "Expected at least 100 new operations, got #{final_ops - initial_ops}"

    # Verify batch operation in history
    session
    |> click(link("Operation History"))
    |> assert_has(css(".batch-operation"))
    |> assert_has(css(".batch-size", text: "100"))
    |> assert_has(css(".batch-duration"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :liveview
  test "storage health monitoring in admin dashboard", %{session: session} do
    # Navigate to health monitoring dashboard
    session
    |> visit("/admin/storage/health")
    |> wait_for(css("[data-phx-main]"), timeout: 5000)
    |> assert_has(css(".health-dashboard"))

    # Verify all adapters show health status
    session
    |> assert_has(css(".adapter-health-card.ets"))
    |> assert_has(css(".adapter-health-card.ecto"))
    |> assert_has(css(".health-status.healthy", count: :any))

    # Verify health metrics displayed
    session
    |> assert_has(css(".latency-metric"))
    |> assert_has(css(".throughput-metric"))
    |> assert_has(css(".memory-usage-metric"))

    # Test health check trigger
    session
    |> click_button("Run Health Check")
    |> wait_for(css(".health-check-running"), timeout: 2000)
    |> wait_for(css(".health-check-complete"), timeout: 10_000)
    |> assert_has(css(".last-check-timestamp"))

    # Verify health history graph
    session
    |> assert_has(css(".health-history-chart"))
    |> assert_has(css(".chart-data-point", count: :any))

    # Verify alerts for any degraded health
    session
    |> click(link("Health Alerts"))
    |> assert_has(css(".alerts-panel"))
    |> assert_has(css(".alert-count"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :liveview
  test "cache invalidation and dashboard state consistency", %{session: session} do
    # Navigate to cache management page
    session
    |> visit("/admin/storage/cache")
    |> assert_has(css(".cache-management"))

    # Write test data to cache
    session
    |> fill_in(css("#cache-key"), with: "consistency-test")
    |> fill_in(css("#cache-value"), with: "original-value")
    |> click_button("Set Cache")
    |> assert_flash(:success, "Cache entry set")

    # Verify in dashboard
    session
    |> visit("/admin/storage")
    |> click(link("Cache Entries"))
    |> assert_has(css(".cache-entry", text: "consistency-test"))
    |> assert_has(css(".cache-value", text: "original-value"))

    # Update cache value
    session
    |> visit("/admin/storage/cache")
    |> fill_in(css("#cache-key"), with: "consistency-test")
    |> fill_in(css("#cache-value"), with: "updated-value")
    |> click_button("Set Cache")

    # Verify dashboard reflects update (LiveView)
    session
    |> visit("/admin/storage")
    |> wait_for(css("[data-phx-main]"), timeout: 5000)
    |> click(link("Cache Entries"))
    |> wait_for(css(".cache-updated"), timeout: 5000)
    |> assert_has(css(".cache-value", text: "updated-value"))

    # Invalidate cache
    session
    |> visit("/admin/storage/cache")
    |> fill_in(css("#invalidate-key"), with: "consistency-test")
    |> click_button("Invalidate")
    |> assert_flash(:success, "Cache entry invalidated")

    # Verify dashboard reflects removal
    session
    |> visit("/admin/storage")
    |> click(link("Cache Entries"))
    |> wait_for(css(".cache-refreshed"), timeout: 5000)
    |> assert_element_not_present(css(".cache-entry", text: "consistency-test"))
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp get_total_operations(session) do
    session
    |> find(css(".metric-total-operations"))
    |> Wallaby.Element.text()
    |> String.replace(~r/[^\d]/, "")
    |> String.to_integer()
  end
end

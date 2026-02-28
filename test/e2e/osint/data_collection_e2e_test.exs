defmodule PrismaticWeb.E2E.OSINT.DataCollectionTest do
  @moduledoc """
  E2E tests for OSINT data collection monitoring and operations.

  Tests data collection infrastructure:
  - Real-time collection monitoring
  - Rate limiting compliance
  - Retry and fallback behavior
  - Data normalization validation
  - Cache hit/miss verification
  - Collection scheduling
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.OSINTMocks

  @moduletag :e2e
  @moduletag :osint
  @moduletag :data_collection
  @moduletag timeout: 90_000

  setup do
    {:ok, mock_server} = PrismaticPlatform.MockServices.start_link(log_requests: true)

    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)

    on_exit(fn -> PrismaticPlatform.MockServices.stop(mock_server) end)

    {:ok, mock_server: mock_server}
  end

  @tag :smoke
  @tag :authenticated
  feature "monitors real-time data collection", %{session: session} do
    # Start a collection job
    session
    |> visit("/osint/collection/monitor")
    |> assert_has(css("h1", text: "Data Collection Monitor"))
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "example.com")
    |> select_dropdown("#collection-type", "Domain Intelligence")
    |> click(button("Start Collection"))

    # Monitor real-time progress
    session
    |> wait_for_text("Collection started", timeout: 3000)
    |> assert_has(css(".collection-progress"))
    |> assert_has(css(".sources-queried"))
    |> assert_has(css(".data-points-collected"))

    # Wait for completion
    session
    |> wait_for_text("Collection complete", timeout: 30_000)
    |> assert_has(css(".collection-status.complete"))
  end

  @tag :authenticated
  test "displays collection progress with live updates", %{session: session} do
    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "8.8.8.8")
    |> select_dropdown("#collection-type", "IP Intelligence")
    |> click(button("Start Collection"))
    |> wait_for_text("Collection started", timeout: 3000)

    # Verify live progress updates (Phoenix LiveView)
    session
    |> assert_has(css(".progress-bar[style*='width']"))
    |> assert_has(css(".sources-active"))
    |> assert_has(css(".eta-remaining"))

    # Verify individual source progress
    session
    |> assert_has(css(".source-progress.shodan"))
    |> assert_has(css(".source-progress.censys"))
    |> assert_has(css(".source-status", count: :any))
  end

  @tag :authenticated
  test "respects rate limiting for sources", %{session: session} do
    # Configure rate-limited response
    OSINTMocks.configure_shodan(scenario: :rate_limited)

    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "8.8.8.8")
    |> click(button("Start Collection"))
    |> wait_for_text("Rate limit encountered", timeout: 5000)

    # Verify rate limit handling
    session
    |> assert_has(css(".rate-limit-warning"))
    |> assert_has(css(".retry-countdown"))
    |> assert_has(css(".source-status.rate-limited.shodan"))

    # Verify automatic retry after delay
    session
    |> wait_for_text("Retrying Shodan...", timeout: 10_000)
  end

  @tag :authenticated
  test "implements exponential backoff on errors", %{session: session} do
    # Configure failing source
    OSINTMocks.configure_censys(scenario: :server_error)

    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "example.com")
    |> click(button("Start Collection"))
    |> wait_for_text("Collection started", timeout: 3000)

    # Monitor retry attempts
    session
    |> wait_for_text("Censys failed - Retry 1/3", timeout: 5000)
    |> assert_has(css(".retry-delay", text: ~r/\d+ seconds/))

    # Verify backoff increases
    session
    |> wait_for_text("Censys failed - Retry 2/3", timeout: 10_000)
    |> assert_has(css(".retry-delay", text: ~r/\d+ seconds/))
  end

  @tag :authenticated
  test "validates data normalization", %{session: session} do
    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "example.com")
    |> click(button("Start Collection"))
    |> wait_for_text("Collection complete", timeout: 30_000)
    |> click(link("View Normalized Data"))

    # Verify normalization applied
    session
    |> assert_has(css(".normalized-data"))
    |> assert_has(css(".field-mapping"))
    |> assert_has(css(".data-quality-score"))

    # Verify consistent schema
    session
    |> assert_has(css(".normalized-field.timestamp"))
    |> assert_has(css(".normalized-field.source"))
    |> assert_has(css(".normalized-field.confidence"))
  end

  @tag :authenticated
  test "tracks cache hit/miss ratios", %{session: session} do
    session
    |> visit("/osint/collection/cache-stats")
    |> assert_has(css("h1", text: "Cache Statistics"))

    # Verify cache metrics
    session
    |> assert_has(css(".cache-hit-ratio"))
    |> assert_has(css(".cache-size"))
    |> assert_has(css(".cache-evictions"))
    |> assert_has(css(".avg-response-time"))

    # View detailed breakdown
    session
    |> assert_has(css(".source-cache-stats"))
    |> assert_has(css(".cache-hit-count"))
    |> assert_has(css(".cache-miss-count"))
  end

  @tag :authenticated
  test "verifies cache freshness", %{session: session} do
    # First collection (cache miss)
    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "8.8.8.8")
    |> click(button("Start Collection"))
    |> wait_for_text("Collection complete", timeout: 30_000)
    |> assert_has(css(".cache-status.miss"))

    # Second collection (cache hit)
    session
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "8.8.8.8")
    |> click(button("Start Collection"))
    |> wait_for_text("Collection complete (cached)", timeout: 5000)
    |> assert_has(css(".cache-status.hit"))
    |> assert_has(css(".cached-at-timestamp"))
  end

  @tag :authenticated
  test "schedules periodic collection", %{session: session} do
    session
    |> visit("/osint/collection/schedule")
    |> click(button("New Scheduled Collection"))
    |> fill_in(text_field("Target"), with: "example.com")
    |> select_dropdown("#collection-type", "Domain Intelligence")
    |> select_dropdown("#frequency", "Daily")
    |> fill_in(text_field("Time"), with: "03:00")
    |> click(button("Schedule Collection"))
    |> assert_has(css(".alert-success", text: "Collection scheduled"))

    # Verify schedule listing
    session
    |> assert_has(css(".scheduled-collection"))
    |> assert_has(css(".schedule-target", text: "example.com"))
    |> assert_has(css(".schedule-frequency", text: "Daily"))
    |> assert_has(css(".next-run-time", text: "03:00"))
  end

  @tag :authenticated
  test "manages collection queue", %{session: session} do
    session
    |> visit("/osint/collection/queue")
    |> assert_has(css("h1", text: "Collection Queue"))

    # Verify queue metrics
    session
    |> assert_has(css(".queue-length"))
    |> assert_has(css(".processing-count"))
    |> assert_has(css(".completed-count"))
    |> assert_has(css(".failed-count"))

    # View queued jobs
    session
    |> assert_has(css(".queue-table"))
    |> assert_has(css(".job-priority"))
    |> assert_has(css(".job-status"))
    |> assert_has(css(".estimated-completion"))
  end

  @tag :authenticated
  test "implements collection priorities", %{session: session} do
    # Start high priority collection
    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "critical-domain.com")
    |> select_dropdown("#priority", "High")
    |> click(button("Start Collection"))
    |> wait_for_text("High priority collection started", timeout: 3000)

    # Verify priority in queue
    session
    |> visit("/osint/collection/queue")
    |> assert_has(css(".job-priority.high"))
    |> assert_has(css(".priority-indicator.high"))
  end

  @tag :authenticated
  test "handles collection cancellation", %{session: session} do
    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "example.com")
    |> click(button("Start Collection"))
    |> wait_for_text("Collection started", timeout: 3000)

    # Cancel running collection
    session
    |> click(button("Cancel Collection"))
    |> assert_has(css(".confirmation-modal"))
    |> click(button("Confirm Cancel"))
    |> wait_for_text("Collection cancelled", timeout: 3000)
    |> assert_has(css(".collection-status.cancelled"))
  end

  @tag :authenticated
  test "exports collection results", %{session: session} do
    session
    |> visit("/osint/collection/monitor")
    |> click(button("Start New Collection"))
    |> fill_in(text_field("Target"), with: "example.com")
    |> click(button("Start Collection"))
    |> wait_for_text("Collection complete", timeout: 30_000)
    |> click(button("Export Results"))
    |> assert_has(css(".export-modal"))

    # Configure export
    session
    |> select_dropdown("#export-format", "JSON")
    |> check(css("#include-raw-data"))
    |> check(css("#include-metadata"))
    |> click(button("Export"))
    |> wait_for_text("Export ready", timeout: 5000)
  end

  @tag :authenticated
  test "displays collection history", %{session: session} do
    session
    |> visit("/osint/collection/history")
    |> assert_has(css("h1", text: "Collection History"))

    # Verify history table
    session
    |> assert_has(css(".history-table"))
    |> assert_has(css(".collection-target"))
    |> assert_has(css(".collection-timestamp"))
    |> assert_has(css(".collection-duration"))
    |> assert_has(css(".collection-status"))

    # Filter history
    session
    |> select_dropdown("#status-filter", "Completed")
    |> assert_has(css(".collection-status.complete", count: :any))
  end
end

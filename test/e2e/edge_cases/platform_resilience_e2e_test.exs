defmodule PrismaticPlatform.E2E.EdgeCases.PlatformResilienceTest do
  @moduledoc """
  Edge Case E2E Tests: Platform Resilience Under Adverse Conditions

  Tests system behavior and recovery capabilities under various failure
  scenarios, network issues, and resource constraints.

  ## Test Coverage (5 tests)

  1. Concurrent failures across multiple domains
  2. Network partition simulation and recovery
  3. Resource exhaustion handling
  4. Service dependency chain failures
  5. Cascading failure prevention

  ## Resilience Patterns Tested

  - Circuit breaker activation and recovery
  - Bulkhead isolation effectiveness
  - Retry policies with exponential backoff
  - Graceful degradation under partial failures
  - Automatic recovery after transient failures
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices
  alias PrismaticPlatform.MockServices.{AgentMocks, LLMMocks, MCPMocks, OSINTMocks}

  @moduletag :e2e
  @moduletag :edge_cases
  @moduletag :resilience
  @moduletag timeout: 300_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Platform Resilience Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :chaos
  test "handles concurrent failures across multiple domains gracefully", %{session: session} do
    # Configure simultaneous failures across domains
    OSINTMocks.configure_shodan(scenario: :server_error)
    OSINTMocks.configure_censys(scenario: :timeout)
    LLMMocks.configure_claude(scenario: :rate_limited)
    MCPMocks.configure_blackboard(scenario: :connection_refused)

    # Create investigation that will trigger all services
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "multi-failure-test@example.com",
      identifier_type: "email",
      priority: "high"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Start investigation workflow
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"), timeout: 5000)

    # Verify individual domain failure indicators appear
    session
    |> wait_for(css(".domain-status.osint.degraded"), timeout: 30_000)
    |> wait_for(css(".domain-status.llm.degraded"), timeout: 30_000)
    |> wait_for(css(".domain-status.mcp.degraded"), timeout: 30_000)

    # Verify circuit breakers activated
    session
    |> assert_has(css(".circuit-breaker.shodan.open"))
    |> assert_has(css(".circuit-breaker.censys.open"))
    |> assert_has(css(".circuit-breaker.claude.open"))

    # Verify fallback mechanisms engaged
    session
    |> assert_has(css(".fallback-active.osint"))
    |> assert_has(css(".fallback-active.llm"))

    # Verify platform-wide health indicator shows degraded (not failed)
    session
    |> visit("/admin/health")
    |> assert_has(css(".platform-status.degraded"))
    |> assert_has(css(".affected-services", count: 4))

    # Restore services and verify recovery
    OSINTMocks.configure_all_osint(scenario: :success)
    LLMMocks.configure_all_llm(scenario: :success)
    MCPMocks.configure_all_mcp(scenario: :success)

    # Wait for circuit breaker recovery (half-open then closed)
    session
    |> wait_for(css(".circuit-breaker.shodan.closed"), timeout: 60_000)
    |> wait_for(css(".platform-status.healthy"), timeout: 60_000)

    # Investigation should eventually complete with partial data
    session
    |> visit(investigation_path)
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)
    |> assert_has(css(".data-completeness-warning"))
    |> assert_has(css(".recovery-log"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :network
  test "network partition simulation and recovery", %{session: session} do
    # Start with healthy services
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)

    # Create and start investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "network-partition@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"), timeout: 5000)

    # Simulate network partition (all services timeout)
    OSINTMocks.configure_all_osint(scenario: :timeout, timeout_ms: 30_000)
    LLMMocks.configure_all_llm(scenario: :timeout, timeout_ms: 30_000)

    # Verify partition detection
    session
    |> wait_for(css(".network-partition-detected"), timeout: 45_000)
    |> assert_has(css(".pending-operations", count: :any))

    # Verify user notification
    session
    |> assert_has(css(".alert.network-issue"))
    |> assert_has(css(".retry-countdown"))

    # Verify operations are queued, not lost
    session
    |> click(link("Pending Operations"))
    |> assert_has(css(".queued-operation.osint"))
    |> assert_has(css(".queued-operation.llm"))

    # Heal the partition
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)
    LLMMocks.configure_all_llm(scenario: :success, latency_ms: 200)

    # Verify automatic retry and recovery
    session
    |> wait_for(css(".network-partition-resolved"), timeout: 60_000)
    |> wait_for(css(".queued-operation", count: 0), timeout: 30_000)
    |> assert_has(css(".operations-resumed"))

    # Verify investigation continues and completes
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)
    |> assert_has(css(".partition-recovery-log"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :resource
  test "resource exhaustion handling", %{session: session} do
    # Capture baseline
    baseline = capture_system_metrics()

    # Create many concurrent investigations to exhaust resources
    investigation_paths = Enum.map(1..15, fn i ->
      session
      |> visit("/investigations/new")
      |> fill_form("#case-form", %{
        identifier: "resource-test-#{i}@example.com",
        identifier_type: "email"
      })
      |> click_button("Create Investigation")

      Wallaby.Browser.current_path(session)
    end)

    # Start all investigations simultaneously
    Enum.each(investigation_paths, fn path ->
      session
      |> visit(path)
      |> click_button("Start Epistemic Run")
    end)

    # Verify resource monitoring kicks in
    session
    |> visit("/admin/resources")
    |> wait_for(css(".resource-pressure.high"), timeout: 30_000)
    |> assert_has(css(".memory-usage-warning"))

    # Verify queuing mechanism activates
    session
    |> assert_has(css(".queue-backpressure-active"))
    |> assert_has(css(".investigations-queued", count: :any))

    # Verify no investigations crash
    session
    |> assert_element_not_present(css(".investigation.crashed"))
    |> assert_element_not_present(css(".system-error.oom"))

    # Verify rate limiting feedback to users
    session
    |> assert_has(css(".rate-limit-notice"))
    |> assert_has(css(".estimated-wait-time"))

    # Wait for some investigations to complete, freeing resources
    session
    |> wait_for(css(".investigation.completed", count: 5), timeout: 180_000)

    # Verify resource recovery
    session
    |> visit("/admin/resources")
    |> wait_for(css(".resource-pressure.normal"), timeout: 60_000)

    # Verify queued investigations now processing
    session
    |> assert_element_not_present(css(".queue-backpressure-active"))

    # All investigations should eventually complete
    session
    |> visit("/investigations?status=any")
    |> wait_for(css(".investigation.completed", count: 15), timeout: 300_000)

    # Verify no data loss
    session
    |> assert_has(css(".total-investigations", text: "15"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :dependency
  test "service dependency chain failures", %{session: session} do
    # Configure upstream failure that cascades downstream
    # MCP fails -> Agents can't coordinate -> OSINT stalls -> LLM has no input
    MCPMocks.configure_blackboard(scenario: :server_error)

    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "dependency-chain@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Verify cascade detection
    session
    |> wait_for(css(".dependency-failure-detected"), timeout: 30_000)
    |> assert_has(css(".failure-source.mcp-blackboard"))
    |> assert_has(css(".affected-downstream.agents"))
    |> assert_has(css(".affected-downstream.osint"))

    # Verify isolation - unrelated services still work
    session
    |> visit("/admin/storage")
    |> assert_has(css(".storage-status.healthy"))

    # Verify dependency graph visualization
    session
    |> visit("/admin/dependencies")
    |> assert_has(css(".dependency-graph"))
    |> assert_has(css(".node.mcp.failed"))
    |> assert_has(css(".edge.blocked", count: :any))

    # Verify partial results available
    session
    |> visit("/investigations")
    |> assert_has(css(".investigation.in-progress"))
    |> click(css(".investigation.in-progress a"))
    |> assert_has(css(".partial-results-available"))

    # Restore MCP
    MCPMocks.configure_all_mcp(scenario: :success)

    # Verify cascade recovery
    session
    |> wait_for(css(".dependency-recovery-in-progress"), timeout: 30_000)
    |> wait_for(css(".all-dependencies-healthy"), timeout: 60_000)

    # Verify investigation resumes and completes
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)
    |> assert_has(css(".cascade-failure-recovered"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :cascade
  test "cascading failure prevention with bulkhead isolation", %{session: session} do
    # Configure one domain to fail catastrophically
    LLMMocks.configure_claude(scenario: :crash)

    # Create multiple investigations to test isolation
    Enum.each(1..5, fn i ->
      session
      |> visit("/investigations/new")
      |> fill_form("#case-form", %{
        identifier: "bulkhead-test-#{i}@example.com",
        identifier_type: "email"
      })
      |> click_button("Create Investigation")
      |> click_button("Start Epistemic Run")
    end)

    # Verify bulkhead isolation activates
    session
    |> visit("/admin/resilience")
    |> wait_for(css(".bulkhead.llm.isolated"), timeout: 30_000)
    |> assert_has(css(".bulkhead.osint.healthy"))
    |> assert_has(css(".bulkhead.storage.healthy"))
    |> assert_has(css(".bulkhead.web.healthy"))

    # Verify LLM failures don't cascade to other domains
    session
    |> assert_has(css(".cascade-prevention.active"))
    |> assert_element_not_present(css(".cascade-detected"))

    # Verify OSINT continues working (bulkhead isolation)
    session
    |> assert_has(css(".osint-operations.continuing"))
    |> assert_has(css(".osint-data-collected"))

    # Verify storage operations continue
    session
    |> visit("/admin/storage")
    |> assert_has(css(".storage-operations.normal"))
    |> assert_has(css(".recent-writes", count: :any))

    # Verify investigations degraded but not failed
    session
    |> visit("/investigations?status=running")
    |> assert_has(css(".investigation.degraded", count: 5))
    |> assert_element_not_present(css(".investigation.failed"))

    # Verify user notifications about degraded mode
    session
    |> assert_has(css(".alert.degraded-mode"))
    |> assert_has(css(".affected-features.llm-analysis"))
    |> assert_has(css(".available-features.osint"))
    |> assert_has(css(".available-features.storage"))

    # Restore LLM service
    LLMMocks.configure_all_llm(scenario: :success)

    # Verify bulkhead recovery
    session
    |> visit("/admin/resilience")
    |> wait_for(css(".bulkhead.llm.healthy"), timeout: 60_000)
    |> assert_has(css(".all-bulkheads-healthy"))

    # Verify investigations recover and complete
    session
    |> visit("/investigations?status=running")
    |> wait_for(css(".investigation.completed", count: 5), timeout: 180_000)
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp capture_system_metrics do
    %{
      memory: :erlang.memory(:total),
      processes: :erlang.system_info(:process_count),
      schedulers: :erlang.system_info(:schedulers_online),
      timestamp: System.monotonic_time(:millisecond)
    }
  end
end

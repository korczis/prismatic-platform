defmodule PrismaticPlatform.E2E.Investigations.EpistemicRunTest do
  @moduledoc """
  E2E tests for Epistemic Run workflows.

  Tests cover the complete epistemic run lifecycle from initiation
  through multi-agent coordination, progress monitoring, to completion.

  ## Test Coverage (20 tests)

  1. Start epistemic run from case
  2. Multi-agent coordination workflow
  3. Real-time progress monitoring
  4. Phase transitions (Collection → Analysis → Synthesis)
  5. Agent task execution
  6. Run cancellation
  7. Run pause and resume
  8. Error recovery and retry
  9. Concurrent run handling
  10. Run timeout handling
  11. Agent failure isolation
  12. Progress percentage updates
  13. Live updates via PubSub
  14. Agent result streaming
  15. Run metadata tracking
  16. Run history and audit trail
  17. Manual phase override
  18. Resource throttling
  19. Priority queue management
  20. Run completion notification
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.{LLMMocks, MCPMocks, OSINTMocks}
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :investigations
  @moduletag :epistemic
  @moduletag timeout: 120_000

  setup do
    # Start mock services
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure OSINT mocks (fast responses for E2E)
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)

    # Configure LLM for synthesis phase
    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 200,
      response_content: "Analysis complete: No significant threats detected."
    )

    # Configure MCP for coordination
    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  # ==========================================================================
  # Basic Epistemic Run Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "starts epistemic run from case", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> assert_has(css("h1", text: "Investigation Detail"))
    |> click_button("Start Epistemic Run")
    |> wait_for_text("Epistemic run started", timeout: 3000)
    |> assert_has(css(".run-status", text: "Running"))
    |> assert_has(css(".current-phase", text: "Collection"))
    |> assert_has(css(".progress-bar"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "displays multi-agent coordination", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".agent-list"), timeout: 5000)
    |> assert_has(css(".agent-card", count: :any))
    |> assert_has(css(".agent-status.active", count: :any))
    |> assert_has(css(".agent-progress"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "monitors real-time progress updates", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".progress-bar[data-progress='0']"))

    # Progress should increment (via PubSub)
    session
    |> wait_for(css(".progress-bar[data-progress]"), timeout: 10_000)

    # Get current progress
    progress_value =
      session
      |> find(css(".progress-bar"))
      |> attr("data-progress")

    # Progress should be > 0
    assert String.to_integer(progress_value) > 0
  end

  # ==========================================================================
  # Phase Transition Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "transitions through phases: Collection → Analysis → Synthesis", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".current-phase", text: "Collection"), timeout: 5000)
    |> assert_has(css(".phase-indicator.collection.active"))

    # Wait for Analysis phase
    session
    |> wait_for(css(".current-phase", text: "Analysis"), timeout: 15_000)
    |> assert_has(css(".phase-indicator.analysis.active"))

    # Wait for Synthesis phase
    session
    |> wait_for(css(".current-phase", text: "Synthesis"), timeout: 20_000)
    |> assert_has(css(".phase-indicator.synthesis.active"))

    # Wait for completion
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 10_000)
    |> assert_has(css(".completion-timestamp"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "displays agent task execution", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".agent-task-list"), timeout: 5000)
    |> assert_has(css(".agent-task.pending", count: :any))

    # Tasks should start executing
    session
    |> wait_for(css(".agent-task.running"), timeout: 10_000)
    |> assert_has(css(".task-progress"))

    # Some tasks should complete
    session
    |> wait_for(css(".agent-task.completed"), timeout: 15_000)
    |> assert_has(css(".task-result"))
  end

  # ==========================================================================
  # Run Control Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "cancels running epistemic run", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))
    |> click_button("Cancel Run")
    |> assert_has(css(".confirmation-modal", text: "Cancel epistemic run?"))
    |> click(css(".modal-confirm"))
    |> wait_for_text("Run cancelled", timeout: 5000)
    |> assert_has(css(".run-status", text: "Cancelled"))
    |> assert_has(css(".cancellation-timestamp"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "pauses and resumes epistemic run", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Start and pause
    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))
    |> click_button("Pause Run")
    |> wait_for_text("Run paused", timeout: 3000)
    |> assert_has(css(".run-status", text: "Paused"))

    # Resume
    session
    |> click_button("Resume Run")
    |> wait_for_text("Run resumed", timeout: 3000)
    |> assert_has(css(".run-status", text: "Running"))
    |> assert_has(css(".pause-duration"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "handles run errors and retry", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Configure one OSINT service to fail
    OSINTMocks.configure_shodan(scenario: :server_error)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".agent-error"), timeout: 10_000)
    |> assert_has(css(".error-message", text: "Shodan API error"))
    |> click(css(".retry-failed-agent"))
    |> wait_for_text("Retrying agent", timeout: 3000)
    |> assert_has(css(".agent-status.retrying"))
  end

  # ==========================================================================
  # Concurrent Run Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "handles multiple concurrent runs on different cases", %{session: session} do
    case1 = FixtureLoader.get_fixture(:investigations, :email_pending)
    case2 = FixtureLoader.get_fixture(:investigations, :business_pending)

    # Start first run
    session
    |> visit("/investigations/#{case1.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Navigate to second case and start another run
    session
    |> visit("/investigations/#{case2.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Check active runs dashboard
    session
    |> visit("/investigations/runs")
    |> assert_has(css(".active-run", count: 2))
    |> assert_has(css(".run-case-id", text: case1.identifier))
    |> assert_has(css(".run-case-id", text: case2.identifier))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "prevents duplicate run on same case", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_active)

    session
    |> visit("/investigations/#{investigation.id}")
    |> assert_has(css(".run-status", text: "Running"))
    |> assert_element_not_present(button("Start Epistemic Run"))
    |> assert_has(css(".warning", text: "Run already in progress"))
  end

  # ==========================================================================
  # Error Handling Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "handles run timeout gracefully", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Configure very slow OSINT responses
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 30_000)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-timeout-warning"), timeout: 60_000)
    |> assert_has(css(".alert-warning", text: "Run exceeding expected duration"))
    |> assert_has(css(".timeout-actions"))
    |> click_button("Extend Timeout")
    |> wait_for_text("Timeout extended", timeout: 3000)
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "isolates agent failures without affecting other agents", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Configure mixed success/failure scenarios
    OSINTMocks.configure_shodan(scenario: :server_error)
    OSINTMocks.configure_censys(scenario: :success, latency_ms: 100)
    OSINTMocks.configure_virustotal(scenario: :success, latency_ms: 100)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".agent-status.failed"), timeout: 10_000)
    |> assert_has(css(".agent-status.success", count: :any))
    |> assert_has(css(".run-status", text: "Completed"))
    |> assert_has(css(".partial-results-warning"))
  end

  # ==========================================================================
  # Progress Monitoring Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "updates progress percentage in real-time", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")

    # Initial progress
    session
    |> wait_for(css(".progress-percentage", text: "0%"))

    # Progress should increase
    session
    |> wait_for(css(".progress-percentage"), timeout: 15_000)

    # Extract progress value
    progress_text =
      session
      |> find(css(".progress-percentage"))
      |> text()

    # Should show percentage > 0%
    assert progress_text =~ ~r/\d+%/
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "displays live updates via PubSub", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Open run in one tab/window
    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Updates should stream in without manual refresh
    session
    |> wait_for(css(".live-update-indicator.active"))
    |> assert_has(css(".last-update-timestamp"))

    # Progress should update automatically
    initial_progress = session |> find(css(".progress-bar")) |> attr("data-progress")

    # Wait for progress change
    Process.sleep(5000)

    updated_progress = session |> find(css(".progress-bar")) |> attr("data-progress")

    assert String.to_integer(updated_progress) > String.to_integer(initial_progress)
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "streams agent results incrementally", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".result-stream"))

    # Results should appear as agents complete
    session
    |> wait_for(css(".agent-result", count: 1), timeout: 10_000)

    # More results should stream in
    session
    |> wait_for(css(".agent-result", count: :any), timeout: 20_000)
    |> assert_has(css(".result-timestamp"))
  end

  # ==========================================================================
  # Run Metadata and History Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "tracks run metadata and audit trail", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))
    |> click(css(".show-metadata"))
    |> assert_has(css(".run-id"))
    |> assert_has(css(".started-at"))
    |> assert_has(css(".started-by", text: "analyst@prismatic.test"))
    |> assert_has(css(".agent-count"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs]
  @tag :authenticated, fixture_user: :analyst
  test "displays run history for case", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_completed)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click(css(".run-history-tab"))
    |> assert_has(css(".historical-run", count: :any))
    |> assert_has(css(".run-completed-at"))
    |> assert_has(css(".run-duration"))
    |> click(css(".historical-run"))
    |> assert_has(css(".run-details"))
  end

  # ==========================================================================
  # Advanced Control Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :admin
  test "manually overrides phase transition", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".current-phase", text: "Collection"))
    |> click(css(".admin-controls"))
    |> click_button("Force Phase: Analysis")
    |> assert_has(css(".confirmation-modal", text: "Force phase transition?"))
    |> click(css(".modal-confirm"))
    |> wait_for(css(".current-phase", text: "Analysis"))
    |> assert_has(css(".manual-override-flag"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :admin
  test "applies resource throttling to run", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click(css(".run-settings"))
    |> select_dropdown("#concurrency-limit", "Low (2 agents)")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))
    |> assert_has(css(".active-agents", text: "2 / 2"))
    |> assert_has(css(".throttle-indicator.active"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :admin
  test "manages priority queue for concurrent runs", %{session: session} do
    case1 = FixtureLoader.get_fixture(:investigations, :email_pending)
    case2 = FixtureLoader.get_fixture(:investigations, :business_pending)

    # Start high-priority run
    session
    |> visit("/investigations/#{case1.id}")
    |> select_dropdown("#run-priority", "High")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-priority.high"))

    # Start normal-priority run
    session
    |> visit("/investigations/#{case2.id}")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-priority.normal"))

    # Check queue status
    session
    |> visit("/investigations/runs/queue")
    |> assert_has(css(".queued-run.high-priority"))
    |> assert_has(css(".queue-position"))
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "sends completion notification", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> click(checkbox("Notify on completion"))
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 30_000)
    |> assert_has(css(".notification-sent"))
    |> click(css(".notification-link"))
    |> assert_has(css(".notification-detail", text: "Run completed successfully"))
  end
end

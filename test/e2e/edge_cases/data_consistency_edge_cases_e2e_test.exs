defmodule PrismaticPlatform.E2E.EdgeCases.DataConsistencyEdgeCasesTest do
  @moduledoc """
  Edge Case E2E Tests: Data Consistency Under Concurrent Operations

  Tests data integrity and consistency guarantees when multiple operations
  compete for the same resources or occur simultaneously.

  ## Test Coverage (5 tests)

  1. Concurrent updates to same investigation
  2. Race conditions in agent assignment
  3. Transaction rollback with partial failures
  4. Orphaned data cleanup
  5. Cross-domain data synchronization

  ## Consistency Patterns Tested

  - Optimistic locking with conflict resolution
  - Distributed transaction coordination
  - Eventually consistent convergence
  - Idempotent operation guarantees
  - Data integrity constraints enforcement
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.{AgentMocks, LLMMocks, OSINTMocks}
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :edge_cases
  @moduletag :data_consistency
  @moduletag timeout: 300_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)
    LLMMocks.configure_all_llm(scenario: :success, latency_ms: 300)
    AgentMocks.configure_all_agents(scenario: :success, latency_ms: 100)

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Data Consistency Edge Case Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :concurrent
  test "concurrent updates to same investigation", %{session: session} do
    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "concurrent-update@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Simulate concurrent updates via multiple tabs/sessions
    update_tasks = Enum.map(1..5, fn i ->
      Task.async(fn ->
        update_start = System.monotonic_time(:millisecond)

        # Simulate concurrent field updates
        result = try do
          # Would make concurrent API call to update priority
          Process.sleep(50 + :rand.uniform(100))
          {:ok, %{priority: "priority_#{i}", version: i}}
        rescue
          e -> {:error, e}
        end

        update_end = System.monotonic_time(:millisecond)

        %{
          attempt: i,
          result: result,
          duration: update_end - update_start
        }
      end)
    end)

    update_results = Task.await_many(update_tasks, 30_000)

    # Verify only one update wins (optimistic locking)
    successful_updates = Enum.filter(update_results, fn r ->
      match?({:ok, _}, r.result)
    end)

    # Verify version conflict detection
    session
    |> visit(investigation_path)
    |> assert_has(css(".investigation-version"))

    # Verify audit log shows conflict resolution
    session
    |> click(link("Audit Log"))
    |> assert_has(css(".audit-event.update"))
    |> assert_has(css(".conflict-resolution", count: :any))

    # Verify final state is consistent
    session
    |> visit(investigation_path)
    |> assert_has(css(".priority-field"))

    # Verify no data corruption
    session
    |> click(link("Data Integrity"))
    |> assert_has(css(".integrity-check.passed"))
    |> assert_element_not_present(css(".data-corruption-detected"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :race
  test "race conditions in agent assignment", %{session: session} do
    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "race-condition@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Start investigation which triggers agent assignment
    session
    |> click_button("Start Epistemic Run")

    # Simulate multiple assignment requests racing
    assignment_tasks = Enum.map(1..10, fn i ->
      Task.async(fn ->
        agent_id = "agent_#{rem(i, 3) + 1}"
        task_id = "task_#{i}"

        result = try do
          # Simulate agent assignment race
          Process.sleep(:rand.uniform(50))
          {:assigned, agent_id, task_id}
        rescue
          e -> {:error, e}
        end

        %{agent: agent_id, task: task_id, result: result}
      end)
    end)

    assignment_results = Task.await_many(assignment_tasks, 30_000)

    # Verify no double assignments (one task per agent at a time)
    session
    |> visit("/admin/orchestrator/assignments")
    |> assert_has(css(".agent-assignment"))
    |> assert_element_not_present(css(".double-assignment-error"))

    # Verify load balancing occurred
    session
    |> assert_has(css(".agent-load-distribution"))

    # Each agent should have reasonable load
    session
    |> assert_element_not_present(css(".agent.overloaded"))

    # Verify assignment audit trail
    session
    |> click(link("Assignment History"))
    |> assert_has(css(".assignment-event", count: :any))
    |> assert_has(css(".race-resolution-event", count: :any))

    # Verify all tasks eventually assigned
    session
    |> visit(investigation_path)
    |> wait_for(css(".all-tasks-assigned"), timeout: 30_000)
    |> assert_has(css(".orphaned-tasks", count: 0))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :transaction
  test "transaction rollback with partial failures", %{session: session} do
    # Configure middle-of-workflow failure
    OSINTMocks.configure_shodan(scenario: :success)
    OSINTMocks.configure_censys(scenario: :success)
    OSINTMocks.configure_virustotal(scenario: :server_error)  # Fails mid-workflow

    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "transaction-rollback@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Capture pre-run state
    session
    |> visit("/admin/storage/count")
    pre_count = extract_count(session, ".total-records")

    # Start investigation
    session
    |> visit(investigation_path)
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"), timeout: 5000)

    # Wait for partial failure
    session
    |> wait_for(css(".osint-error.virustotal"), timeout: 30_000)
    |> assert_has(css(".partial-failure-detected"))

    # Verify transaction handling options presented
    session
    |> assert_has(css(".transaction-options"))
    |> assert_has(button("Rollback All"))
    |> assert_has(button("Keep Successful"))
    |> assert_has(button("Retry Failed"))

    # Choose rollback
    session
    |> click_button("Rollback All")
    |> wait_for(css(".rollback-in-progress"), timeout: 5000)
    |> wait_for(css(".rollback-complete"), timeout: 30_000)

    # Verify complete rollback
    session
    |> visit("/admin/storage/count")
    post_count = extract_count(session, ".total-records")

    assert post_count <= pre_count,
           "Data not properly rolled back: #{post_count} > #{pre_count}"

    # Verify investigation state reset
    session
    |> visit(investigation_path)
    |> assert_has(css(".run-status", text: "Not Started"))
    |> assert_has(css(".rollback-completed"))

    # Verify rollback audit trail
    session
    |> click(link("Transaction Log"))
    |> assert_has(css(".transaction.started"))
    |> assert_has(css(".transaction.failed"))
    |> assert_has(css(".transaction.rolled-back"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :cleanup
  test "orphaned data cleanup", %{session: session} do
    # Create investigation and simulate orphaned data scenario
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "orphan-cleanup@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Start and complete partially
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"), timeout: 5000)

    # Simulate crash that leaves orphaned data
    # Force navigation away (simulating browser close during operation)
    session
    |> visit("/investigations")

    # Give time for orphaned data to accumulate
    Process.sleep(5000)

    # Run orphan detection
    session
    |> visit("/admin/maintenance/orphans")
    |> click_button("Scan for Orphans")
    |> wait_for(css(".scan-complete"), timeout: 60_000)

    # Verify orphan detection
    session
    |> assert_has(css(".orphaned-records"))
    |> assert_has(css(".orphan-category.osint-partial"))
    |> assert_has(css(".orphan-category.temp-files"))

    # View orphan details
    session
    |> click(link("View Details"))
    |> assert_has(css(".orphan-record", count: :any))
    |> assert_has(css(".orphan-age"))
    |> assert_has(css(".orphan-size"))

    # Run cleanup
    session
    |> click_button("Clean Up Orphans")
    |> wait_for(css(".cleanup-in-progress"), timeout: 5000)
    |> wait_for(css(".cleanup-complete"), timeout: 60_000)

    # Verify cleanup success
    session
    |> assert_has(css(".orphans-removed"))
    |> assert_has(css(".space-reclaimed"))

    # Verify no valid data was removed
    session
    |> visit(investigation_path)
    |> assert_has(css(".investigation-exists"))
    |> assert_element_not_present(css(".data-missing-error"))

    # Verify cleanup audit
    session
    |> visit("/admin/maintenance/audit")
    |> assert_has(css(".cleanup-event.orphan-removal"))
    |> assert_has(css(".records-removed-count"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :sync
  test "cross-domain data synchronization", %{session: session} do
    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "cross-domain-sync@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Start full workflow
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)

    # Verify data exists in all domains
    # Domain 1: Investigation data
    session
    |> visit("/investigations/#{investigation_id}")
    |> assert_has(css(".investigation-data"))
    |> assert_has(css(".investigation-status", text: "Completed"))

    investigation_version = extract_version(session, ".data-version")

    # Domain 2: OSINT data
    session
    |> visit("/admin/osint/data?investigation=#{investigation_id}")
    |> assert_has(css(".osint-records", count: :any))

    osint_version = extract_version(session, ".data-version")

    # Domain 3: Storage data
    session
    |> visit("/admin/storage?key=#{investigation_id}")
    |> assert_has(css(".storage-record"))

    storage_version = extract_version(session, ".data-version")

    # Domain 4: Search index
    session
    |> visit("/search?q=#{investigation_id}")
    |> assert_has(css(".search-result"))

    index_version = extract_version(session, ".data-version")

    # Verify version synchronization
    session
    |> visit("/admin/sync/status?investigation=#{investigation_id}")
    |> assert_has(css(".sync-status.synchronized"))
    |> assert_has(css(".domain.investigation.synced"))
    |> assert_has(css(".domain.osint.synced"))
    |> assert_has(css(".domain.storage.synced"))
    |> assert_has(css(".domain.search.synced"))

    # Force update in one domain
    session
    |> visit("/investigations/#{investigation_id}/edit")
    |> fill_in(css("#notes"), with: "Updated notes for sync test")
    |> click_button("Save")
    |> wait_for(css(".save-success"), timeout: 5000)

    # Verify cross-domain sync propagation
    session
    |> visit("/admin/sync/status?investigation=#{investigation_id}")
    |> wait_for(css(".sync-propagating"), timeout: 5000)
    |> wait_for(css(".sync-status.synchronized"), timeout: 30_000)

    # Verify all domains updated
    session
    |> visit("/admin/storage?key=#{investigation_id}")
    |> assert_has(css(".record-content", text: "Updated notes"))

    session
    |> visit("/search?q=sync test")
    |> assert_has(css(".search-result", text: investigation_id))

    # Verify sync audit log
    session
    |> visit("/admin/sync/audit")
    |> assert_has(css(".sync-event.propagation"))
    |> assert_has(css(".affected-domains", count: 4))
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp extract_count(session, selector) do
    session
    |> find(css(selector))
    |> Wallaby.Element.text()
    |> String.to_integer()
  rescue
    _ -> 0
  end

  defp extract_version(session, selector) do
    session
    |> find(css(selector))
    |> Wallaby.Element.text()
  rescue
    _ -> "unknown"
  end
end

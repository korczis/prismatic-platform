defmodule Prismatic.Integration.IntelligenceFusionWorkflowTest do
  @moduledoc """
  End-to-end integration tests for Intelligence Fusion workflows.

  Tests complete workflows across OSINT → DD → Academy systems with
  real data flow and state management.

  ## Test Coverage

  - Complete email investigation workflow
  - Czech company investigation workflow
  - Domain investigation workflow
  - Partial failure handling
  - Cross-system data lineage validation
  - Session recovery and persistence
  - Performance under concurrent load

  ## Integration Points Tested

  1. OSINT tool execution and result collection
  2. DD entity creation from OSINT findings
  3. Academy case generation from DD entities
  4. PubSub event coordination between systems
  5. Session state persistence across workflow phases
  6. Error propagation and recovery across system boundaries
  """

  use ExUnit.Case, async: false

  import Prismatic.IntelligenceFusionHelpers

  alias Prismatic.Intelligence.Fusion.SessionCoordinator
  alias Prismatic.{OSINT, DD, Academy}

  # Test timeout for complete workflows
  @workflow_timeout 60_000
  @setup_timeout 15_000

  setup_all do
    # Start all required services for integration testing
    start_supervised!({Phoenix.PubSub, name: PrismaticWeb.PubSub})
    start_supervised!(Prismatic.Repo)

    # Mock external service dependencies
    setup_test_environment()

    on_exit(fn ->
      cleanup_test_environment()
    end)

    :ok
  end

  setup do
    # Start fresh for each test
    start_supervised!(Prismatic.Intelligence.Fusion.SessionRegistry)
    start_supervised!(SessionCoordinator)

    # Setup unique test data
    test_identifier = "integration_test_#{System.unique_integer()}"

    %{test_identifier: test_identifier}
  end

  describe "complete email investigation workflow" do
    @tag :integration
    @tag timeout: @workflow_timeout
    test "executes full OSINT → DD → Academy pipeline", %{test_identifier: test_id} do
      test_email = "#{test_id}@suspicious-domain.com"

      # Step 1: Create fusion session
      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_email,
          entity_type: :email,
          user_id: "integration_test_user_#{test_id}",
          workflow_type: :comprehensive_investigation,
          options: %{test_mode: true}
        })

      # Verify initial state
      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :initialized
      assert session.target_entity == test_email
      assert session.entity_type == :email

      # Step 2: Execute OSINT phase
      assert_session_progresses_through_osint(session_id, test_email)

      # Step 3: Verify DD entity creation from OSINT findings
      assert_dd_entity_created_from_osint(session_id, test_email)

      # Step 4: Verify Academy case generation from DD entity
      assert_academy_case_generated_from_dd(session_id, test_email)

      # Step 5: Verify complete data lineage
      {:ok, final_session} = SessionCoordinator.get_session(session_id)
      assert_session_data_lineage(final_session)

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :test_complete)
    end

    @tag :integration
    @tag timeout: @workflow_timeout
    test "handles partial failures gracefully", %{test_identifier: test_id} do
      test_email = "#{test_id}_partial@failure-test.com"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_email,
          entity_type: :email,
          user_id: "partial_failure_user_#{test_id}",
          workflow_type: :comprehensive_investigation,
          options: %{test_mode: true, simulate_failures: true}
        })

      # Start OSINT with some tools that will fail
      :ok =
        SessionCoordinator.start_osint_phase(session_id, %{
          tools: [
            # Should succeed
            "email-intelligence-specialist",
            # Will fail
            "nonexistent-tool",
            # Should succeed
            "osint-engines-specialist",
            # Will timeout
            "timeout-test-tool"
          ],
          timeout: 15_000
        })

      # Wait for OSINT completion with partial failures
      {:ok, session} = wait_for_session_state(session_id, :dd_processing, 20_000)

      # Should still progress despite partial failures
      assert session.workflow_state.current_phase == :dd_processing

      # Should have some successful findings
      osint_findings = session.workflow_state.metadata.osint_findings || []
      assert length(osint_findings) > 0

      # Should have recorded errors
      errors = session.workflow_state.metadata.errors || []
      assert length(errors) > 0

      # Should continue to completion
      {:ok, final_session} = wait_for_session_state(session_id, :completed, 30_000)
      assert final_session.workflow_state.current_phase == :completed

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :test_complete)
    end

    @tag :integration
    test "maintains session state consistency across restarts", %{test_identifier: test_id} do
      test_email = "#{test_id}_persistence@test.com"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_email,
          entity_type: :email,
          user_id: "persistence_user_#{test_id}",
          workflow_type: :comprehensive_investigation
        })

      # Progress to OSINT collection
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{
        progress: 0.4,
        findings_count: 2,
        test_metadata: "persistence_test_data"
      })

      {:ok, pre_restart_session} = SessionCoordinator.get_session(session_id)
      assert pre_restart_session.workflow_state.current_phase == :osint_collection

      # Simulate coordinator restart
      GenServer.stop(SessionCoordinator, :normal)
      start_supervised!(SessionCoordinator)

      # Verify session state recovery
      {:ok, recovered_session} = SessionCoordinator.get_session(session_id)
      assert recovered_session.workflow_state.current_phase == :osint_collection
      assert recovered_session.workflow_state.progress == 0.4
      assert recovered_session.workflow_state.metadata.findings_count == 2
      assert recovered_session.workflow_state.metadata.test_metadata == "persistence_test_data"

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :test_complete)
    end
  end

  describe "czech company investigation workflow" do
    @tag :integration
    @tag timeout: @workflow_timeout
    test "investigates Czech company through full pipeline", %{test_identifier: test_id} do
      # Czech company IČO for testing
      test_ico = "#{String.pad_leading(Integer.to_string(:rand.uniform(99_999_999)), 8, "0")}"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_ico,
          entity_type: :ico,
          user_id: "czech_company_user_#{test_id}",
          workflow_type: :czech_company_investigation,
          options: %{test_mode: true}
        })

      # Execute OSINT phase with Czech-specific tools
      :ok =
        SessionCoordinator.start_osint_phase(session_id, %{
          tools: [
            "czech-business-intelligence-specialist",
            "osint-engines-specialist"
          ],
          timeout: 45_000
        })

      # Wait for completion
      {:ok, final_session} = wait_for_session_state(session_id, :completed, 50_000)

      # Verify company-specific data collection
      assert final_session.workflow_state.current_phase == :completed

      # Check that company-specific data is present
      dd_entity = final_session.workflow_state.metadata.dd_entity
      assert dd_entity.identifier == test_ico
      assert dd_entity.identifier_type == :ico

      # Should have company-specific metadata
      metadata = dd_entity.metadata

      assert Map.has_key?(metadata, "company_name") ||
               Map.has_key?(metadata, "business_registry_data")

      # Verify Academy case is appropriate for company investigation
      academy_case = final_session.workflow_state.metadata.academy_case
      assert academy_case.case_type == :company_investigation
      assert academy_case.difficulty in [:intermediate, :advanced]

      # Should have company-specific investigation template
      template = academy_case.investigation_template
      assert template["company_analysis_required"] == true

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :test_complete)
    end

    @tag :integration
    test "handles Czech registry API failures gracefully", %{test_identifier: test_id} do
      test_ico = "#{String.pad_leading(Integer.to_string(:rand.uniform(99_999_999)), 8, "0")}"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_ico,
          entity_type: :ico,
          user_id: "czech_failure_user_#{test_id}",
          workflow_type: :czech_company_investigation,
          options: %{test_mode: true, simulate_registry_failures: true}
        })

      # Start OSINT with registry that will fail
      :ok =
        SessionCoordinator.start_osint_phase(session_id, %{
          tools: ["czech-business-intelligence-specialist"],
          timeout: 30_000
        })

      # Should handle failure gracefully
      {:ok, session} =
        wait_for_session_state(session_id, [:dd_processing, :error_recovery, :failed], 35_000)

      case session.workflow_state.current_phase do
        :failed ->
          # Acceptable outcome for complete registry failure
          assert session.workflow_state.metadata.error_reason != nil

        :error_recovery ->
          # Should be attempting recovery
          assert session.workflow_state.retry_count > 0

        :dd_processing ->
          # Progressed despite failures (using fallback data)
          assert session.workflow_state.metadata.errors != nil
      end

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :test_complete)
    end
  end

  describe "domain investigation workflow" do
    @tag :integration
    @tag timeout: @workflow_timeout
    test "analyzes suspicious domain through pipeline", %{test_identifier: test_id} do
      test_domain = "suspicious-#{test_id}-domain.com"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_domain,
          entity_type: :domain,
          user_id: "domain_investigation_user_#{test_id}",
          workflow_type: :domain_investigation,
          options: %{test_mode: true}
        })

      :ok =
        SessionCoordinator.start_osint_phase(session_id, %{
          tools: [
            "domain-intelligence-specialist",
            "osint-engines-specialist"
          ],
          timeout: 30_000
        })

      # Wait for completion
      {:ok, final_session} = wait_for_session_state(session_id, :completed, 35_000)

      # Verify domain-specific analysis
      assert final_session.workflow_state.current_phase == :completed

      dd_entity = final_session.workflow_state.metadata.dd_entity
      assert dd_entity.identifier == test_domain
      assert dd_entity.identifier_type == :domain

      # Should have domain-specific data
      metadata = dd_entity.metadata

      assert Map.has_key?(metadata, "whois_data") || Map.has_key?(metadata, "dns_records") ||
               Map.has_key?(metadata, "domain_reputation")

      academy_case = final_session.workflow_state.metadata.academy_case
      assert academy_case.case_type == :domain_investigation

      # Domain investigations should include domain analysis
      assert academy_case.investigation_template["domain_analysis_required"] == true

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :test_complete)
    end
  end

  describe "concurrent workflow execution" do
    @tag :integration
    @tag timeout: 90_000
    test "handles multiple concurrent investigations", %{test_identifier: test_id} do
      investigation_count = 5

      # Create multiple concurrent investigations
      concurrent_tasks =
        for i <- 1..investigation_count do
          Task.async(fn ->
            target_entity = "concurrent_#{test_id}_#{i}@example.com"

            {:ok, session_id} =
              SessionCoordinator.create_session(%{
                target_entity: target_entity,
                entity_type: :email,
                user_id: "concurrent_user_#{test_id}_#{i}",
                workflow_type: :comprehensive_investigation,
                options: %{test_mode: true}
              })

            # Execute workflow
            :ok =
              SessionCoordinator.start_osint_phase(session_id, %{
                tools: ["email-intelligence-specialist"],
                timeout: 20_000
              })

            # Wait for completion
            case wait_for_session_state(session_id, :completed, 25_000) do
              {:ok, final_session} ->
                {session_id, :completed, final_session}

              {:error, :timeout} ->
                {:ok, current_session} = SessionCoordinator.get_session(session_id)
                {session_id, :timeout, current_session}
            end
          end)
        end

      results = Task.await_many(concurrent_tasks, 80_000)

      # Analyze results
      completed_count =
        Enum.count(results, fn {_id, status, _session} -> status == :completed end)

      timeout_count = Enum.count(results, fn {_id, status, _session} -> status == :timeout end)

      # At least 80% should complete successfully
      assert completed_count >= investigation_count * 0.8

      # Verify no session interference
      session_ids = Enum.map(results, fn {id, _status, _session} -> id end)
      assert length(Enum.uniq(session_ids)) == investigation_count

      # Cleanup
      for {session_id, _status, _session} <- results do
        SessionCoordinator.terminate_session(session_id, :concurrent_test_complete)
      end
    end

    @tag :integration
    test "maintains session isolation under concurrent load", %{test_identifier: test_id} do
      # Create sessions for different entity types concurrently
      entity_configs = [
        {:email, "isolation_#{test_id}_email@test.com"},
        {:domain, "isolation-#{test_id}-domain.com"},
        {:ico, "12345678"}
      ]

      concurrent_tasks =
        for {entity_type, entity} <- entity_configs do
          Task.async(fn ->
            {:ok, session_id} =
              SessionCoordinator.create_session(%{
                target_entity: entity,
                entity_type: entity_type,
                user_id: "isolation_user_#{test_id}_#{entity_type}",
                workflow_type:
                  case entity_type do
                    :ico -> :czech_company_investigation
                    :domain -> :domain_investigation
                    _ -> :comprehensive_investigation
                  end,
                options: %{test_mode: true}
              })

            # Update with entity-specific metadata
            SessionCoordinator.update_session_metadata(session_id, %{
              entity_specific: "#{entity_type}_specific_data",
              unique_value: "#{entity}_unique"
            })

            {session_id, entity_type, entity}
          end)
        end

      results = Task.await_many(concurrent_tasks, 10_000)

      # Verify each session maintained its unique data
      for {session_id, entity_type, entity} <- results do
        {:ok, session} = SessionCoordinator.get_session(session_id)

        assert session.entity_type == entity_type
        assert session.target_entity == entity
        assert session.workflow_state.metadata.entity_specific == "#{entity_type}_specific_data"
        assert session.workflow_state.metadata.unique_value == "#{entity}_unique"

        # Cleanup
        SessionCoordinator.terminate_session(session_id, :isolation_test_complete)
      end
    end
  end

  describe "cross-system event coordination" do
    @tag :integration
    test "maintains proper event ordering across systems", %{test_identifier: test_id} do
      test_email = "#{test_id}_event_ordering@test.com"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_email,
          entity_type: :email,
          user_id: "event_ordering_user_#{test_id}",
          workflow_type: :comprehensive_investigation
        })

      # Subscribe to session events to track ordering
      session_topic = "intelligence_fusion:session:#{session_id}"
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, session_topic)

      events_received = []

      # Start workflow and collect events
      SessionCoordinator.start_osint_phase(session_id, %{
        tools: ["email-intelligence-specialist"],
        timeout: 20_000
      })

      # Collect events for reasonable time
      events_received = collect_events([], 15_000)

      # Verify event sequence makes sense
      assert length(events_received) > 0

      # Events should be in chronological order
      timestamps = Enum.map(events_received, & &1.payload.timestamp)
      assert timestamps == Enum.sort(timestamps, &(DateTime.compare(&1, &2) != :gt))

      # Should see progression through workflow phases
      phase_events =
        events_received
        |> Enum.filter(&(&1.event == "state_changed"))
        |> Enum.map(& &1.payload.new_state)

      expected_phases = [:osint_collection, :dd_processing, :academy_generation, :completed]
      actual_phases = Enum.take(phase_events, length(expected_phases))

      # Should follow expected sequence (allowing for some variation in test environment)
      assert :osint_collection in actual_phases

      assert Enum.find_index(actual_phases, &(&1 == :osint_collection)) <
               Enum.find_index(actual_phases, &(&1 == :dd_processing))

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :event_ordering_test_complete)
    end

    @tag :integration
    test "handles out-of-order events gracefully", %{test_identifier: test_id} do
      test_email = "#{test_id}_ooo_events@test.com"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_email,
          entity_type: :email,
          user_id: "ooo_events_user_#{test_id}",
          workflow_type: :comprehensive_investigation
        })

      # Send DD completion event before OSINT completion (out of order)
      dd_event = %{
        event_type: "dd_entity_created",
        session_id: session_id,
        entity: %{
          id: "ooo_entity_#{test_id}",
          identifier: test_email,
          metadata: %{test: "out_of_order_data"}
        }
      }

      # This should be queued or handled gracefully
      :ok = SessionCoordinator.handle_dd_event(dd_event)

      {:ok, session} = SessionCoordinator.get_session(session_id)
      # Should not advance
      assert session.workflow_state.current_phase == :initialized

      # Now send proper OSINT completion
      simulate_osint_completion(session_id, [
        %{tool: "email-intel", data: %{test: "proper_order"}, confidence: 0.8}
      ])

      # Should now process events in correct order
      {:ok, updated_session} = wait_for_session_state(session_id, :academy_generation, 10_000)

      # Should have processed both events
      assert updated_session.workflow_state.current_phase == :academy_generation
      assert updated_session.workflow_state.metadata.dd_entity.id == "ooo_entity_#{test_id}"

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :ooo_test_complete)
    end
  end

  describe "error propagation and recovery" do
    @tag :integration
    test "propagates errors across system boundaries", %{test_identifier: test_id} do
      test_email = "#{test_id}_error_propagation@test.com"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_email,
          entity_type: :email,
          user_id: "error_propagation_user_#{test_id}",
          workflow_type: :comprehensive_investigation,
          options: %{test_mode: true, simulate_dd_errors: true}
        })

      # Start OSINT which should succeed
      simulate_osint_completion(session_id, [
        %{tool: "email-intel", data: %{breach_count: 1}, confidence: 0.8}
      ])

      # Wait for DD processing (which will fail due to simulate_dd_errors)
      {:ok, session} = wait_for_session_state(session_id, [:error_recovery, :failed], 15_000)

      case session.workflow_state.current_phase do
        :error_recovery ->
          # Should be attempting recovery
          assert session.workflow_state.retry_count > 0
          assert session.workflow_state.metadata.last_error != nil

        :failed ->
          # Acceptable if DD errors are unrecoverable
          assert session.workflow_state.metadata.error_reason != nil
      end

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :error_propagation_test_complete)
    end

    @tag :integration
    test "recovers from transient system failures", %{test_identifier: test_id} do
      test_email = "#{test_id}_recovery@test.com"

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: test_email,
          entity_type: :email,
          user_id: "recovery_user_#{test_id}",
          workflow_type: :comprehensive_investigation,
          options: %{test_mode: true, simulate_transient_failures: true}
        })

      # Start workflow that will encounter transient failures
      SessionCoordinator.start_osint_phase(session_id, %{
        tools: ["email-intelligence-specialist"],
        timeout: 25_000
      })

      # Should eventually recover and complete
      case wait_for_session_state(session_id, [:completed, :failed], 30_000) do
        {:ok, final_session} ->
          if final_session.workflow_state.current_phase == :completed do
            # Should show evidence of recovery
            assert final_session.workflow_state.retry_count > 0 ||
                     length(final_session.workflow_state.metadata.errors || []) > 0
          else
            # If failed, should have exhausted retries
            assert final_session.workflow_state.retry_count >= 3
          end

        {:error, :timeout} ->
          # Acceptable in test environment with simulated failures
          {:ok, session} = SessionCoordinator.get_session(session_id)
          assert session.workflow_state.current_phase in [:error_recovery, :osint_collection]
      end

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :recovery_test_complete)
    end
  end

  describe "performance under load" do
    @tag :integration
    @tag :performance
    test "maintains acceptable performance with multiple active workflows", %{
      test_identifier: test_id
    } do
      workflow_count = 10
      # 30 seconds
      max_acceptable_time_per_workflow = 30_000

      # Measure time to create and process multiple workflows
      start_time = System.monotonic_time(:millisecond)

      performance_tasks =
        for i <- 1..workflow_count do
          Task.async(fn ->
            target_entity = "performance_#{test_id}_#{i}@test.com"
            workflow_start = System.monotonic_time(:millisecond)

            {:ok, session_id} =
              SessionCoordinator.create_session(%{
                target_entity: target_entity,
                entity_type: :email,
                user_id: "performance_user_#{test_id}_#{i}",
                workflow_type: :comprehensive_investigation,
                options: %{test_mode: true}
              })

            # Execute simplified workflow
            :ok =
              SessionCoordinator.start_osint_phase(session_id, %{
                tools: ["email-intelligence-specialist"],
                timeout: 20_000
              })

            # Wait for completion
            final_result =
              case wait_for_session_state(
                     session_id,
                     :completed,
                     max_acceptable_time_per_workflow
                   ) do
                {:ok, session} ->
                  workflow_end = System.monotonic_time(:millisecond)
                  duration = workflow_end - workflow_start
                  {session_id, :completed, duration}

                {:error, :timeout} ->
                  workflow_end = System.monotonic_time(:millisecond)
                  duration = workflow_end - workflow_start
                  {session_id, :timeout, duration}
              end

            # Cleanup
            SessionCoordinator.terminate_session(session_id, :performance_test_complete)

            final_result
          end)
        end

      results = Task.await_many(performance_tasks, max_acceptable_time_per_workflow + 10_000)
      end_time = System.monotonic_time(:millisecond)

      total_time = end_time - start_time

      completed_workflows =
        Enum.count(results, fn {_id, status, _duration} -> status == :completed end)

      # Performance assertions
      completion_rate = completed_workflows / workflow_count

      assert completion_rate >= 0.8,
             "Completion rate #{completion_rate} below acceptable threshold"

      average_time_per_workflow = total_time / workflow_count

      assert average_time_per_workflow < max_acceptable_time_per_workflow,
             "Average time per workflow #{average_time_per_workflow}ms exceeds limit"

      # Verify no significant performance degradation across workflows
      durations = Enum.map(results, fn {_id, _status, duration} -> duration end)
      max_duration = Enum.max(durations)
      min_duration = Enum.min(durations)

      performance_variance = (max_duration - min_duration) / min_duration
      assert performance_variance < 2.0, "Performance variance too high: #{performance_variance}"
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp setup_test_environment do
    # Mock external services and dependencies
    Application.put_env(:prismatic, :test_mode, true)
    Application.put_env(:prismatic, :intelligence_fusion_test_mode, true)

    # Setup test database if needed
    :ok
  end

  defp cleanup_test_environment do
    Application.delete_env(:prismatic, :test_mode)
    Application.delete_env(:prismatic, :intelligence_fusion_test_mode)
    :ok
  end

  defp assert_session_progresses_through_osint(session_id, target_entity) do
    # Start OSINT phase
    :ok =
      SessionCoordinator.start_osint_phase(session_id, %{
        tools: ["email-intelligence-specialist", "osint-engines-specialist"],
        timeout: 30_000
      })

    # Should transition to OSINT collection
    {:ok, osint_session} = wait_for_session_state(session_id, :osint_collection, 5_000)
    assert osint_session.workflow_state.current_phase == :osint_collection

    # Should eventually complete OSINT and move to DD processing
    {:ok, dd_session} = wait_for_session_state(session_id, :dd_processing, 35_000)
    assert dd_session.workflow_state.current_phase == :dd_processing

    # Should have OSINT findings
    osint_findings = dd_session.workflow_state.metadata.osint_findings || []
    assert length(osint_findings) > 0, "Expected OSINT findings but got none"

    dd_session
  end

  defp assert_dd_entity_created_from_osint(session_id, target_entity) do
    # Wait for Academy generation phase (indicates DD completed)
    {:ok, academy_session} = wait_for_session_state(session_id, :academy_generation, 15_000)

    # Should have DD entity
    dd_entity = academy_session.workflow_state.metadata.dd_entity
    assert dd_entity != nil, "Expected DD entity but got nil"
    assert dd_entity.identifier == target_entity
    assert dd_entity.identifier_type == determine_entity_type(target_entity)

    academy_session
  end

  defp assert_academy_case_generated_from_dd(session_id, target_entity) do
    # Wait for completion
    {:ok, final_session} = wait_for_session_state(session_id, :completed, 10_000)

    # Should have Academy case
    academy_case = final_session.workflow_state.metadata.academy_case
    assert academy_case != nil, "Expected Academy case but got nil"
    assert academy_case.identifier == target_entity
    assert academy_case.case_id != nil

    final_session
  end

  defp determine_entity_type(identifier) do
    cond do
      String.contains?(identifier, "@") -> :email
      String.match?(identifier, ~r/^\d{8}$/) -> :ico
      String.match?(identifier, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) -> :ip
      String.contains?(identifier, ".") -> :domain
      true -> :unknown
    end
  end

  defp collect_events(events, 0), do: events

  defp collect_events(events, remaining_ms) do
    receive do
      %Phoenix.Socket.Broadcast{} = event ->
        collect_events([event | events], remaining_ms - 100)
    after
      100 ->
        collect_events(events, remaining_ms - 100)
    end
  end

  # Allow waiting for any of multiple states
  defp wait_for_session_state(session_id, target_states, timeout) when is_list(target_states) do
    wait_for_session_state_multi(
      session_id,
      target_states,
      timeout,
      System.monotonic_time(:millisecond)
    )
  end

  defp wait_for_session_state(session_id, target_state, timeout) when is_atom(target_state) do
    wait_for_session_state(session_id, [target_state], timeout)
  end

  defp wait_for_session_state_multi(session_id, target_states, timeout, start_time) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time > timeout do
      {:error, :timeout}
    else
      case SessionCoordinator.get_session(session_id) do
        {:ok, session} ->
          if session.workflow_state.current_phase in target_states do
            {:ok, session}
          else
            :timer.sleep(200)
            wait_for_session_state_multi(session_id, target_states, timeout, start_time)
          end

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp assert_session_data_lineage(session) do
    # Should have OSINT findings
    osint_findings = session.workflow_state.metadata.osint_findings || []
    assert length(osint_findings) > 0, "Expected OSINT findings in session lineage"

    # Should have DD entity
    dd_entity = session.workflow_state.metadata.dd_entity
    assert dd_entity != nil, "Expected DD entity in session lineage"
    assert dd_entity.id != nil, "Expected DD entity to have ID"

    # Should have Academy case
    academy_case = session.workflow_state.metadata.academy_case
    assert academy_case != nil, "Expected Academy case in session lineage"
    assert academy_case.case_id != nil, "Expected Academy case to have case_id"

    # Verify data lineage connections
    assert dd_entity.identifier == session.target_entity,
           "DD entity identifier should match session target"

    assert academy_case.identifier == session.target_entity,
           "Academy case identifier should match session target"

    # Verify timestamps are in correct order
    osint_timestamp = get_earliest_finding_timestamp(osint_findings)
    dd_timestamp = dd_entity.created_at
    academy_timestamp = academy_case.created_at

    assert DateTime.compare(osint_timestamp, dd_timestamp) in [:lt, :eq],
           "OSINT should complete before or at DD creation"

    assert DateTime.compare(dd_timestamp, academy_timestamp) in [:lt, :eq],
           "DD should complete before or at Academy creation"

    :ok
  end

  defp get_earliest_finding_timestamp(findings) do
    findings
    |> Enum.map(&(&1[:timestamp] || DateTime.utc_now()))
    |> Enum.min(DateTime, fn -> DateTime.utc_now() end)
  end
end

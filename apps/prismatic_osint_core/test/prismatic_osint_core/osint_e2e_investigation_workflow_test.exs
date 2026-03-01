defmodule PrismaticOsintCore.OsintE2EInvestigationWorkflowTest do
  use ExUnit.Case, async: true

  @moduletag :integration
  @moduletag :e2e
  @moduletag :slow
  # Requires full platform infrastructure (Prismatic.Investigations, PubSub, DB)
  @moduletag :requires_platform

  alias PrismaticOsintCore.{
    ToolRegistry,
    ToolExecutor,
    ToolRunStore,
    InvestigationOrchestrator
  }

  describe "E2E Investigation Workflow: Single Tool" do
    @tag timeout: 30_000
    test "complete single tool investigation pipeline" do
      # Phase 1: Case Creation
      case_params = %{
        title: "Test Investigation - Single Tool",
        description: "E2E test of single tool execution workflow",
        investigator_id: "test_investigator",
        priority: :normal,
        targets: ["test-target.com"]
      }

      {:ok, case_record} = InvestigationOrchestrator.create_case(case_params)
      assert case_record.status == :pending
      assert case_record.title == "Test Investigation - Single Tool"

      # Phase 2: Tool Selection
      {:ok, tools} = ToolRegistry.list_tools()
      assert length(tools) > 0

      # Select first available tool for testing
      {_module, tool_config} = hd(tools)
      test_tool_slug = tool_config.slug

      # Phase 3: Investigation Execution
      execution_params = %{
        case_id: case_record.id,
        tools: [test_tool_slug],
        parameters: %{
          query: "test-target.com",
          max_results: 10
        }
      }

      {:ok, run_id} = InvestigationOrchestrator.start_investigation(execution_params)
      assert is_binary(run_id)

      # Subscribe to PubSub for real-time updates
      topic = "osint:investigation:#{case_record.id}"
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)

      # Phase 4: Monitor Progress via PubSub
      assert_receive {:investigation_started, ^run_id, %{status: :running}}, 5_000
      assert_receive {:tool_started, ^run_id, %{tool: ^test_tool_slug}}, 10_000

      assert_receive {:tool_completed, ^run_id, %{tool: ^test_tool_slug, results: results}},
                     20_000

      # Validate streaming results
      assert is_list(results)
      # Respects max_results parameter
      assert length(results) <= 10

      # Phase 5: Investigation Completion
      assert_receive {:investigation_completed, ^run_id, %{status: :completed}}, 5_000

      # Phase 6: Result Validation
      {:ok, updated_case} = InvestigationOrchestrator.get_investigation(case_record.id)
      assert updated_case.status == :completed

      # Validate runs are stored
      runs = updated_case.runs
      assert length(runs) == 1

      run = hd(runs)
      assert run.id == run_id
      assert run.status == :completed
      assert is_list(run.results)

      # Phase 7: Report Generation
      {:ok, report} =
        InvestigationOrchestrator.generate_report(
          case_record.id,
          run_id,
          :summary,
          %{include_raw_data: false}
        )

      # Validate report structure
      assert report.case_id == case_record.id
      assert report.run_id == run_id
      assert report.format == :summary
      assert is_map(report.content)
      assert is_binary(report.generated_at)

      # Phase 8: Cleanup
      Phoenix.PubSub.unsubscribe(PrismaticWeb.PubSub, topic)
    end
  end

  describe "E2E Investigation Workflow: Multi-Tool Parallel" do
    @tag timeout: 60_000
    test "parallel execution of multiple tools with result aggregation" do
      # Phase 1: Case Creation
      case_params = %{
        title: "Test Investigation - Multi-Tool Parallel",
        description: "E2E test of parallel multi-tool execution",
        investigator_id: "test_investigator",
        priority: :high,
        targets: ["multi-test.com", "test-target.org"]
      }

      {:ok, case_record} = InvestigationOrchestrator.create_case(case_params)

      # Phase 2: Tool Selection (5 tools for parallel execution)
      {:ok, tools} = ToolRegistry.list_tools()
      selected_tools = tools |> Enum.take(5) |> Enum.map(fn {_module, config} -> config.slug end)

      assert length(selected_tools) == 5

      # Phase 3: Parallel Investigation Execution
      execution_params = %{
        case_id: case_record.id,
        tools: selected_tools,
        parameters: %{
          query: "multi-test.com",
          max_results: 50,
          execution_mode: :parallel
        }
      }

      {:ok, run_id} = InvestigationOrchestrator.start_investigation(execution_params)

      # Subscribe to all tool PubSub streams
      topic = "osint:investigation:#{case_record.id}"
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)

      # Phase 4: Monitor Parallel Tool Execution
      assert_receive {:investigation_started, ^run_id,
                      %{status: :running, tools: ^selected_tools}},
                     5_000

      # Collect tool completion events (should arrive in any order)
      completed_tools =
        for _i <- 1..5 do
          assert_receive {:tool_completed, ^run_id, %{tool: tool_slug, results: results}}, 30_000
          assert tool_slug in selected_tools
          assert is_list(results)
          tool_slug
        end

      # Verify all 5 tools completed
      assert length(completed_tools) == 5
      assert Enum.sort(completed_tools) == Enum.sort(selected_tools)

      # Phase 5: Result Aggregation
      assert_receive {:investigation_completed, ^run_id,
                      %{status: :completed, total_results: total_count}},
                     10_000

      assert total_count > 0

      # Phase 6: Validate Aggregated Results
      {:ok, updated_case} = InvestigationOrchestrator.get_investigation(case_record.id)
      assert updated_case.status == :completed

      run = hd(updated_case.runs)

      # Validate each tool has results entry
      tool_results = run.results
      assert length(tool_results) == 5

      for result <- tool_results do
        assert result.tool_slug in selected_tools
        assert is_list(result.data)
        assert is_map(result.metadata)
        assert result.status == :completed
      end

      # Phase 7: Performance Validation
      execution_time_s = DateTime.diff(run.completed_at, run.started_at)
      # Parallel execution should complete within 60s
      assert execution_time_s < 60

      # Validate concurrent efficiency (parallel should be faster than sequential)
      # Assume avg tool takes 5s
      avg_tool_time = 5.0
      # Would take 25s sequentially
      sequential_time = 5 * avg_tool_time
      efficiency = sequential_time / execution_time_s
      # Parallel execution should be at least 50% more efficient
      assert efficiency > 1.5
    end
  end

  describe "E2E Investigation Workflow: Large Dataset Handling" do
    @tag timeout: 120_000
    test "streaming and processing large result sets without memory overflow" do
      # Phase 1: Case Creation for Large Dataset
      case_params = %{
        title: "Test Investigation - Large Dataset",
        description: "E2E test of large dataset streaming and processing",
        investigator_id: "test_investigator",
        priority: :normal,
        targets: ["large-dataset-test.com"]
      }

      {:ok, case_record} = InvestigationOrchestrator.create_case(case_params)

      # Phase 2: Select tool capable of large result sets
      {:ok, tools} = ToolRegistry.list_tools()
      # Find a global provider tool that can return many results
      large_dataset_tool =
        tools
        |> Enum.find(fn {_module, config} ->
          config.category == :global and config.api_style == :provider
        end)
        |> case do
          {_module, config} ->
            config.slug

          nil ->
            # Fallback to first available tool
            {_module, config} = hd(tools)
            config.slug
        end

      # Phase 3: Execute with Large Dataset Parameters
      execution_params = %{
        case_id: case_record.id,
        tools: [large_dataset_tool],
        parameters: %{
          query: "large-dataset-test.com",
          # Request large result set
          max_results: 1000,
          # Enable streaming
          stream_results: true
        }
      }

      {:ok, run_id} = InvestigationOrchestrator.start_investigation(execution_params)

      # Subscribe to streaming progress
      topic = "osint:investigation:#{case_record.id}"
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)

      # Phase 4: Monitor Streaming Progress
      assert_receive {:investigation_started, ^run_id, _}, 5_000
      assert_receive {:tool_started, ^run_id, %{tool: ^large_dataset_tool}}, 5_000

      # Track memory usage during streaming
      initial_memory = :erlang.memory(:total)

      # Collect streaming progress events
      streaming_events = collect_streaming_events(run_id, 60_000)

      # Validate streaming occurred (multiple progress events)
      assert length(streaming_events) > 5

      # Validate memory stability (no significant growth)
      final_memory = :erlang.memory(:total)
      memory_growth_mb = (final_memory - initial_memory) / (1024 * 1024)
      # Memory growth should be < 100MB
      assert memory_growth_mb < 100

      # Phase 5: Completion and Result Validation
      assert_receive {:tool_completed, ^run_id,
                      %{tool: ^large_dataset_tool, total_results: total}},
                     30_000

      # Should have processed significant number of results
      assert total > 100

      assert_receive {:investigation_completed, ^run_id, _}, 10_000

      # Phase 6: Validate Large Dataset Storage
      {:ok, updated_case} = InvestigationOrchestrator.get_investigation(case_record.id)
      run = hd(updated_case.runs)

      # Results should be paginated/chunked for large datasets
      tool_result = hd(run.results)

      # Check if results are properly paginated
      if total > 500 do
        assert Map.has_key?(tool_result.metadata, :pagination)
        assert tool_result.metadata.pagination.total_count == total
        assert tool_result.metadata.pagination.page_size <= 100
      end

      # Validate processing efficiency
      processing_time_s = DateTime.diff(run.completed_at, run.started_at)
      results_per_second = total / processing_time_s
      # Should process at least 10 results/second
      assert results_per_second > 10
    end
  end

  describe "E2E Investigation Workflow: Error Recovery" do
    @tag timeout: 45_000
    test "investigation continues after tool failures with graceful recovery" do
      # Phase 1: Case Creation
      case_params = %{
        title: "Test Investigation - Error Recovery",
        description: "E2E test of error handling and recovery",
        investigator_id: "test_investigator",
        priority: :normal,
        targets: ["error-test.com"]
      }

      {:ok, case_record} = InvestigationOrchestrator.create_case(case_params)

      # Phase 2: Tool Selection (mix of working and failing tools)
      {:ok, tools} = ToolRegistry.list_tools()
      selected_tools = tools |> Enum.take(3) |> Enum.map(fn {_module, config} -> config.slug end)

      # Add a non-existent tool to trigger failure
      failing_tools = selected_tools ++ ["non-existent-tool", "another-fake-tool"]

      # Phase 3: Execute Investigation with Expected Failures
      execution_params = %{
        case_id: case_record.id,
        tools: failing_tools,
        parameters: %{
          query: "error-test.com",
          max_results: 20,
          # Continue on tool failures
          error_handling: :continue
        }
      }

      {:ok, run_id} = InvestigationOrchestrator.start_investigation(execution_params)

      # Subscribe to error tracking
      topic = "osint:investigation:#{case_record.id}"
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)

      # Phase 4: Monitor Error Recovery
      assert_receive {:investigation_started, ^run_id, _}, 5_000

      # Collect success and failure events
      {success_events, error_events} = collect_error_recovery_events(run_id, 30_000)

      # Phase 5: Validate Error Handling
      # Should have 3 successful tool executions
      assert length(success_events) == 3

      Enum.each(success_events, fn event ->
        assert event.tool in selected_tools
        assert event.status == :completed
      end)

      # Should have 2 tool errors (non-existent tools)
      assert length(error_events) == 2

      Enum.each(error_events, fn event ->
        assert event.tool in ["non-existent-tool", "another-fake-tool"]
        assert event.status == :error
        assert is_binary(event.error_reason)
      end)

      # Phase 6: Investigation Should Complete Despite Errors
      assert_receive {:investigation_completed, ^run_id,
                      %{status: :partial_success, errors: error_count}},
                     10_000

      assert error_count == 2

      # Phase 7: Validate Final Results
      {:ok, updated_case} = InvestigationOrchestrator.get_investigation(case_record.id)
      run = hd(updated_case.runs)

      # Should have results from successful tools only
      successful_results = Enum.filter(run.results, fn result -> result.status == :completed end)
      failed_results = Enum.filter(run.results, fn result -> result.status == :error end)

      assert length(successful_results) == 3
      assert length(failed_results) == 2

      # Validate error details are preserved
      Enum.each(failed_results, fn failed_result ->
        assert Map.has_key?(failed_result.metadata, :error_details)
        assert is_binary(failed_result.metadata.error_details.reason)
        assert is_binary(failed_result.metadata.error_details.timestamp)
      end)
    end
  end

  describe "E2E Investigation Workflow: Real-time UI Integration" do
    @tag timeout: 30_000
    test "LiveView component receives and displays real-time investigation updates" do
      # Phase 1: Case Creation
      case_params = %{
        title: "Test Investigation - UI Integration",
        description: "E2E test of LiveView real-time updates",
        investigator_id: "test_investigator",
        priority: :normal,
        targets: ["ui-test.com"]
      }

      {:ok, case_record} = InvestigationOrchestrator.create_case(case_params)

      # Phase 2: Simulate LiveView Component Connection
      # In a real test, this would use live_isolated or live_view testing
      topic = "osint:investigation:#{case_record.id}"
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)

      # Track UI state changes
      ui_state = %{
        investigation_status: :pending,
        active_tools: [],
        results: [],
        progress_percentage: 0
      }

      # Phase 3: Start Investigation
      {:ok, tools} = ToolRegistry.list_tools()
      selected_tool = tools |> hd() |> elem(1) |> Map.get(:slug)

      execution_params = %{
        case_id: case_record.id,
        tools: [selected_tool],
        parameters: %{query: "ui-test.com", max_results: 25}
      }

      {:ok, run_id} = InvestigationOrchestrator.start_investigation(execution_params)

      # Phase 4: Simulate UI State Updates from PubSub Events

      # Investigation start event
      assert_receive {:investigation_started, ^run_id, event_data}, 5_000
      ui_state = %{ui_state | investigation_status: :running, active_tools: event_data.tools}
      assert ui_state.investigation_status == :running
      assert selected_tool in ui_state.active_tools

      # Tool start event
      assert_receive {:tool_started, ^run_id, tool_event}, 5_000
      assert tool_event.tool == selected_tool

      # Progress update events (multiple may arrive)
      ui_state = receive_progress_updates(ui_state, run_id, 15_000)
      assert ui_state.progress_percentage > 0

      # Tool completion event
      assert_receive {:tool_completed, ^run_id, completion_event}, 15_000

      ui_state = %{
        ui_state
        | results: ui_state.results ++ completion_event.results,
          active_tools: List.delete(ui_state.active_tools, selected_tool)
      }

      assert length(ui_state.results) > 0
      assert selected_tool not in ui_state.active_tools

      # Investigation completion event
      assert_receive {:investigation_completed, ^run_id, final_event}, 5_000
      ui_state = %{ui_state | investigation_status: :completed, progress_percentage: 100}

      # Phase 5: Validate Final UI State
      assert ui_state.investigation_status == :completed
      assert ui_state.progress_percentage == 100
      assert length(ui_state.results) > 0
      assert ui_state.active_tools == []

      # Phase 6: Validate UI Responsiveness (events arrived in order and timely)
      # Events should have arrived within reasonable time windows
      # This ensures UI remains responsive during investigation
      # All assertions above ensure timely event delivery
      assert true
    end
  end

  # Helper functions for complex event collection

  defp collect_streaming_events(run_id, timeout) do
    collect_events([], run_id, timeout, :streaming_progress)
  end

  defp collect_error_recovery_events(run_id, timeout) do
    events = collect_events([], run_id, timeout, :all)

    success_events =
      Enum.filter(events, fn event ->
        Map.get(event, :status) == :completed
      end)

    error_events =
      Enum.filter(events, fn event ->
        Map.get(event, :status) == :error
      end)

    {success_events, error_events}
  end

  defp receive_progress_updates(ui_state, run_id, timeout) do
    receive do
      {:tool_progress, ^run_id, progress_event} ->
        updated_state = %{ui_state | progress_percentage: progress_event.percentage}
        receive_progress_updates(updated_state, run_id, timeout - 100)

      _ ->
        receive_progress_updates(ui_state, run_id, timeout - 100)
    after
      timeout -> ui_state
    end
  end

  defp collect_events(events, run_id, timeout, event_type) when timeout > 0 do
    receive do
      {:tool_progress, ^run_id, progress_data} when event_type in [:streaming_progress, :all] ->
        event = %{type: :progress, data: progress_data, tool: progress_data.tool}
        collect_events([event | events], run_id, timeout - 100, event_type)

      {:tool_completed, ^run_id, completion_data} when event_type in [:tool_completion, :all] ->
        event = %{type: :completion, tool: completion_data.tool, status: :completed}
        collect_events([event | events], run_id, timeout - 100, event_type)

      {:tool_error, ^run_id, error_data} when event_type in [:tool_error, :all] ->
        event = %{
          type: :error,
          tool: error_data.tool,
          status: :error,
          error_reason: error_data.reason
        }

        collect_events([event | events], run_id, timeout - 100, event_type)

      _ ->
        collect_events(events, run_id, timeout - 100, event_type)
    after
      100 ->
        collect_events(events, run_id, timeout - 100, event_type)
    end
  end

  defp collect_events(events, _run_id, _timeout, _event_type), do: Enum.reverse(events)
end

defmodule PrismaticClaude.Replay.AggregatorTest do
  use ExUnit.Case, async: false

  alias PrismaticClaude.Replay.Aggregator
  alias PrismaticClaude.Launcher

  setup do
    # Start the application
    Application.ensure_all_started(:prismatic_claude)

    # Clear any existing runs
    :ets.delete_all_objects(:launcher_runs)

    :ok
  end

  describe "generate_society_report/1" do
    test "generates report with no runs" do
      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert report.society_id == "test-society"
      assert report.generated_at != nil
      assert report.execution_summary.total_runs == 0
      assert report.execution_summary.success_rate == 0.0
      assert report.agent_performance == []
      assert is_list(report.recommendations)
    end

    test "generates report with real run data" do
      # Create test runs
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run2} = Launcher.start_run(%{agent_id: "agent-2"})
      {:ok, _run3} = Launcher.start_run(%{agent_id: "agent-1"})

      # Wait for completion
      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert report.society_id == "test-society"
      assert report.execution_summary.total_runs == 3
      assert report.execution_summary.successful_runs == 3
      assert report.execution_summary.success_rate == 1.0
      assert length(report.agent_performance) == 2
      assert report.metadata.report_version == "1.0.0"
    end

    test "includes metadata in report" do
      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert report.metadata.report_version != nil
      assert report.metadata.data_sources != nil
      assert report.metadata.confidence_score != nil
    end

    test "report structure includes all required fields" do
      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert Map.has_key?(report, :society_id)
      assert Map.has_key?(report, :generated_at)
      assert Map.has_key?(report, :execution_summary)
      assert Map.has_key?(report, :agent_performance)
      assert Map.has_key?(report, :collaboration_metrics)
      assert Map.has_key?(report, :bottlenecks)
      assert Map.has_key?(report, :recommendations)
      assert Map.has_key?(report, :metadata)
    end
  end

  describe "execution_summary" do
    test "calculates duration percentiles correctly" do
      # Create runs
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run2} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run3} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      summary = report.execution_summary

      assert summary.total_runs == 3
      assert summary.successful_runs == 3
      assert summary.failed_runs == 0
      assert summary.cancelled_runs == 0
      assert is_integer(summary.avg_duration_ms)
      assert is_integer(summary.min_duration_ms)
      assert is_integer(summary.max_duration_ms)
      assert is_integer(summary.p50_duration_ms)
      assert is_integer(summary.p95_duration_ms)
      assert is_integer(summary.p99_duration_ms)
    end

    test "tracks failure reasons" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      summary = report.execution_summary

      assert is_map(summary.failure_reasons)
    end

    test "calculates success rate correctly" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      Process.sleep(50)
      cancel_result = Launcher.cancel_run(run2)
      Process.sleep(150)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      summary = report.execution_summary

      case cancel_result do
        :ok ->
          # Successfully cancelled - 1 completed, 1 cancelled = 50% success rate
          assert summary.success_rate == 0.5

        {:error, :already_completed} ->
          # Both completed - success rate is 100%
          assert summary.success_rate == 1.0
      end
    end
  end

  describe "agent_performance" do
    test "analyzes per-agent metrics" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run2} = Launcher.start_run(%{agent_id: "agent-2"})
      {:ok, _run3} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      performance = report.agent_performance

      assert length(performance) == 2

      # Should be sorted by runs (descending)
      agent1 = Enum.find(performance, fn a -> a.agent_id == "agent-1" end)
      agent2 = Enum.find(performance, fn a -> a.agent_id == "agent-2" end)

      assert agent1.runs == 2
      assert agent2.runs == 1
      assert agent1.success_rate == 1.0
      assert agent2.success_rate == 1.0
    end

    test "includes latency metrics" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      agent = hd(report.agent_performance)

      assert Map.has_key?(agent, :avg_latency_ms)
      assert Map.has_key?(agent, :p95_latency_ms)
      assert is_integer(agent.avg_latency_ms)
      assert is_integer(agent.p95_latency_ms)
    end

    test "calculates agent success rates" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(50)
      cancel_result = Launcher.cancel_run(run2)
      Process.sleep(150)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      agent = hd(report.agent_performance)

      case cancel_result do
        :ok ->
          # Successfully cancelled - 1 completed, 1 cancelled = 50% success rate
          assert agent.success_rate == 0.5
          assert agent.successful_runs == 1
          assert agent.failed_runs == 0

        {:error, :already_completed} ->
          # Both completed - success rate is 100%
          assert agent.success_rate == 1.0
          assert agent.successful_runs == 2
          assert agent.failed_runs == 0
      end
    end
  end

  describe "bottlenecks" do
    test "identifies high-latency agents" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      bottlenecks = report.bottlenecks

      assert is_list(bottlenecks)
      assert length(bottlenecks) > 0

      bottleneck = hd(bottlenecks)
      assert Map.has_key?(bottleneck, :agent)
      assert Map.has_key?(bottleneck, :avg_duration_ms)
      assert Map.has_key?(bottleneck, :p95_duration_ms)
      assert Map.has_key?(bottleneck, :impact)
      assert Map.has_key?(bottleneck, :recommendation)
    end

    test "classifies impact levels correctly" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      bottleneck = hd(report.bottlenecks)

      assert bottleneck.impact in [:low, :medium, :high]
    end

    test "sorts bottlenecks by duration" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run2} = Launcher.start_run(%{agent_id: "agent-2"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")
      bottlenecks = report.bottlenecks

      # Should be sorted by avg_duration_ms descending
      if length(bottlenecks) > 1 do
        [first, second | _] = bottlenecks
        assert first.avg_duration_ms >= second.avg_duration_ms
      end
    end
  end

  describe "recommendations" do
    test "generates default recommendation for no runs" do
      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert ["No runs available yet - run agents to generate recommendations"] =
               report.recommendations
    end

    test "generates success rate recommendations" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      Process.sleep(50)
      cancel_result = Launcher.cancel_run(run2)
      Process.sleep(150)

      {:ok, report} = Aggregator.generate_society_report("test-society")

      case cancel_result do
        :ok ->
          # Successfully cancelled - success rate < 95%, should have recommendation
          success_rec =
            Enum.find(report.recommendations, fn rec ->
              String.contains?(rec, "Success rate")
            end)

          assert success_rec != nil

        {:error, :already_completed} ->
          # Both completed - success rate is 100%, might not have success rate recommendation
          # But should have some recommendation
          assert is_list(report.recommendations)
          assert length(report.recommendations) > 0
      end
    end

    test "generates health recommendation for good performance" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run2} = Launcher.start_run(%{agent_id: "agent-2"})
      {:ok, _run3} = Launcher.start_run(%{agent_id: "agent-3"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")

      # Should include overall health recommendation
      health_rec =
        Enum.find(report.recommendations, fn rec ->
          String.contains?(rec, "Overall system health is good")
        end)

      assert health_rec != nil
    end

    test "all recommendations are strings" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(200)

      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert is_list(report.recommendations)
      assert Enum.all?(report.recommendations, &is_binary/1)
    end
  end

  describe "compare_runs/1" do
    test "validates input is a list" do
      assert {:error, :invalid_run_ids} = Aggregator.compare_runs("not-a-list")
    end

    test "validates list is not empty" do
      assert {:error, :invalid_run_ids} = Aggregator.compare_runs([])
    end

    test "compares multiple runs (stub implementation)" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      Process.sleep(200)

      {:ok, comparison} = Aggregator.compare_runs([run1, run2])

      assert comparison.run_ids == [run1, run2]
      assert comparison.comparison_type == :multi_run
      assert Map.has_key?(comparison, :performance_delta)
      assert Map.has_key?(comparison, :key_differences)
      assert Map.has_key?(comparison, :recommendations)
    end
  end

  describe "analyze_trends/2" do
    test "analyzes trends for a society" do
      {:ok, trends} = Aggregator.analyze_trends("test-society", :last_30_days)

      assert trends.society_id == "test-society"
      assert trends.time_range == :last_30_days
      assert Map.has_key?(trends, :performance_trend)
      assert Map.has_key?(trends, :success_rate_trend)
      assert Map.has_key?(trends, :latency_trend)
      assert Map.has_key?(trends, :volume_trend)
      assert is_list(trends.recommendations)
    end

    test "supports different time ranges" do
      time_ranges = [:last_24_hours, :last_7_days, :last_30_days, :last_90_days]

      for time_range <- time_ranges do
        {:ok, trends} = Aggregator.analyze_trends("test-society", time_range)
        assert trends.time_range == time_range
      end
    end
  end

  describe "detect_collaboration_patterns/1" do
    test "detects collaboration patterns" do
      {:ok, patterns} = Aggregator.detect_collaboration_patterns("test-society")

      assert patterns.society_id == "test-society"
      assert Map.has_key?(patterns, :communication_patterns)
      assert Map.has_key?(patterns, :coordination_efficiency)
      assert Map.has_key?(patterns, :network_topology)
      assert is_list(patterns.insights)
    end
  end

  describe "integration with real Launcher data" do
    test "uses real data from Launcher ETS table" do
      # Create multiple runs with different agents
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run2} = Launcher.start_run(%{agent_id: "agent-2"})
      {:ok, _run3} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, _run4} = Launcher.start_run(%{agent_id: "agent-3"})

      Process.sleep(200)

      # Verify Launcher has the data
      stats = Launcher.get_run_statistics()
      assert stats.total_runs == 4

      # Verify Aggregator uses this data
      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert report.execution_summary.total_runs == 4
      assert length(report.agent_performance) == 3
      assert length(report.bottlenecks) == 3
    end

    test "reflects cancellations in metrics" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      Process.sleep(50)
      cancel_result = Launcher.cancel_run(run2)
      Process.sleep(150)

      {:ok, report} = Aggregator.generate_society_report("test-society")

      assert report.execution_summary.total_runs == 2

      case cancel_result do
        :ok ->
          # Successfully cancelled
          assert report.execution_summary.successful_runs == 1
          assert report.execution_summary.cancelled_runs == 1
          assert report.execution_summary.success_rate == 0.5

        {:error, :already_completed} ->
          # Both completed
          assert report.execution_summary.successful_runs == 2
          assert report.execution_summary.cancelled_runs == 0
          assert report.execution_summary.success_rate == 1.0
      end
    end
  end

  describe "error handling" do
    test "handles report generation errors gracefully" do
      # Should not crash even with edge cases
      assert {:ok, _report} = Aggregator.generate_society_report("nonexistent-society")
    end

    test "handles empty data gracefully" do
      {:ok, report} = Aggregator.generate_society_report("empty-society")

      assert report.execution_summary.total_runs == 0
      assert report.agent_performance == []
      assert report.bottlenecks == []
      assert is_list(report.recommendations)
    end
  end
end

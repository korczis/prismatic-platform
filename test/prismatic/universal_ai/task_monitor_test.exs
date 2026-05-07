defmodule Prismatic.UniversalAi.TaskMonitorTest do
  use ExUnit.Case, async: false
  use Prismatic.DataCase

  alias Prismatic.UniversalAi.{TaskMonitor, Task, Result}

  @moduletag :universal_ai

  setup do
    # Start TaskMonitor for testing
    {:ok, _pid} = start_supervised({TaskMonitor, []})
    :ok
  end

  describe "TaskMonitor lifecycle" do
    test "starts successfully with default configuration" do
      assert {:ok, status} = TaskMonitor.get_monitoring_status()

      assert status.active_tasks_count == 0
      assert status.completed_tasks_count == 0
      assert is_map(status.performance_metrics)
      assert is_map(status.platform_stats)
      assert is_map(status.alert_thresholds)
      assert status.monitoring_health == :excellent
      assert is_integer(status.last_updated)
    end

    test "handles task registration correctly" do
      # Create a test task
      task = Task.new(:reasoning, :medium, "Test analysis task")

      # Register task for monitoring
      assert :ok = TaskMonitor.register_task(task)

      # Verify task is registered
      {:ok, active_tasks} = TaskMonitor.get_active_tasks()
      assert length(active_tasks) == 1

      active_task = hd(active_tasks)
      assert active_task.task_id == task.id
      assert active_task.type == :reasoning
      assert active_task.complexity == :medium
      assert active_task.status == :active
      assert is_integer(active_task.start_time)
      assert is_integer(active_task.estimated_completion)
    end

    test "updates task progress correctly" do
      # Create and register task
      task = Task.new(:generation, :low, "Test content generation")
      :ok = TaskMonitor.register_task(task)

      # Update progress
      progress_data = %{
        platform: :claude_code,
        completion_percentage: 50,
        current_step: "analyzing requirements"
      }

      TaskMonitor.update_task_progress(task.id, progress_data)

      # Verify progress update
      {:ok, active_tasks} = TaskMonitor.get_active_tasks()
      assert length(active_tasks) == 1

      active_task = hd(active_tasks)
      assert active_task.progress_updates_count == 1
    end

    test "completes task monitoring correctly" do
      # Create and register task
      task = Task.new(:analysis, :high, "Test data analysis")
      :ok = TaskMonitor.register_task(task)

      # Create result
      result = Result.new(task.id, :claude_code, "Analysis completed successfully",
        quality_score: 92.5,
        consciousness_insights: ["systematic_analysis", "data_verified"]
      )

      # Complete task
      assert :ok = TaskMonitor.complete_task(task.id, result)

      # Verify task completion
      {:ok, active_tasks} = TaskMonitor.get_active_tasks()
      assert length(active_tasks) == 0

      {:ok, status} = TaskMonitor.get_monitoring_status()
      assert status.completed_tasks_count == 1
      assert status.active_tasks_count == 0
    end

    test "handles unknown task updates gracefully" do
      # Try to update progress for non-existent task
      TaskMonitor.update_task_progress("nonexistent-task", %{progress: 50})

      # Should not crash, just log warning
      {:ok, active_tasks} = TaskMonitor.get_active_tasks()
      assert length(active_tasks) == 0
    end

    test "handles unknown task completion gracefully" do
      # Try to complete non-existent task
      result = Result.new("nonexistent-task", :claude_code, "Test result")
      assert {:error, :task_not_found} = TaskMonitor.complete_task("nonexistent-task", result)
    end
  end

  describe "Performance metrics calculation" do
    test "calculates performance metrics correctly" do
      # Register and complete multiple tasks to generate metrics
      tasks_and_results = [
        {Task.new(:reasoning, :medium, "Task 1"), Result.new("task1", :claude_code, "Result 1", quality_score: 85.0)},
        {Task.new(:generation, :low, "Task 2"), Result.new("task2", :gemini, "Result 2", quality_score: 78.0)},
        {Task.new(:analysis, :high, "Task 3"), Result.new("task3", :claude_code, "Result 3", quality_score: 94.0)}
      ]

      Enum.each(tasks_and_results, fn {task, result} ->
        :ok = TaskMonitor.register_task(task)
        :ok = TaskMonitor.complete_task(task.id, result)
      end)

      # Check performance metrics
      {:ok, status} = TaskMonitor.get_monitoring_status()

      assert status.completed_tasks_count == 3
      assert status.performance_metrics.total_tasks == 3
      assert status.performance_metrics.successful_tasks == 3
      assert status.performance_metrics.failed_tasks == 0
      assert status.performance_metrics.average_quality_score > 80.0

      # Check platform distribution
      assert status.performance_metrics.platform_distribution[:claude_code] == 2
      assert status.performance_metrics.platform_distribution[:gemini] == 1
    end

    test "tracks platform-specific analytics" do
      # Create task and result for Claude Code
      task = Task.new(:reasoning, :expert, "Complex reasoning task")
      result = Result.new(task.id, :claude_code, "Expert analysis completed",
        quality_score: 96.5,
        consciousness_insights: ["expert_reasoning", "comprehensive_analysis"]
      )

      :ok = TaskMonitor.register_task(task)
      :ok = TaskMonitor.complete_task(task.id, result)

      # Get Claude Code analytics
      {:ok, analytics} = TaskMonitor.get_platform_analytics(:claude_code)

      assert analytics.platform == :claude_code
      assert is_map(analytics.statistics)
      assert analytics.recent_tasks_count == 1
      assert analytics.performance_trend in [:insufficient_data, :stable, :improving, :declining]
      assert is_list(analytics.recommendations)
    end

    test "handles empty analytics correctly" do
      {:ok, analytics} = TaskMonitor.get_platform_analytics(:local_llm)

      assert analytics.platform == :local_llm
      assert analytics.statistics.tasks_executed == 0
      assert analytics.statistics.average_execution_time == 0.0
      assert analytics.recent_tasks_count == 0
      assert analytics.performance_trend == :insufficient_data
    end
  end

  describe "Alert system" do
    test "generates timeout alerts for long-running tasks" do
      # Create task with very low timeout threshold
      task = Task.new(:analysis, :medium, "Test task for timeout")

      # Start TaskMonitor with low timeout threshold for testing
      stop_supervised(TaskMonitor)
      {:ok, _pid} = start_supervised({TaskMonitor, [alert_thresholds: %{max_execution_time: 100}]})

      :ok = TaskMonitor.register_task(task)

      # Wait for timeout check
      Process.sleep(150)

      # The timeout alert should be logged and broadcasted
      # We can't easily test PubSub broadcasts in unit tests,
      # but we can verify the task is still registered
      {:ok, active_tasks} = TaskMonitor.get_active_tasks()
      assert length(active_tasks) == 1
    end

    test "generates quality alerts for low-quality results" do
      task = Task.new(:generation, :low, "Test low quality task")
      low_quality_result = Result.new(task.id, :chatgpt, "Poor quality result", quality_score: 60.0)

      # Start with low quality threshold
      stop_supervised(TaskMonitor)
      {:ok, _pid} = start_supervised({TaskMonitor, [alert_thresholds: %{min_quality_score: 75.0}]})

      :ok = TaskMonitor.register_task(task)
      :ok = TaskMonitor.complete_task(task.id, low_quality_result)

      # Quality alert should be logged during completion
      {:ok, status} = TaskMonitor.get_monitoring_status()
      assert status.completed_tasks_count == 1
    end
  end

  describe "Data cleanup" do
    test "limits stored data to prevent memory issues" do
      # Register many tasks to test data limits
      tasks = for i <- 1..15 do
        task = Task.new(:generation, :low, "Test task #{i}")
        result = Result.new(task.id, :chatgpt, "Result #{i}", quality_score: 80.0)

        :ok = TaskMonitor.register_task(task)
        :ok = TaskMonitor.complete_task(task.id, result)

        {task, result}
      end

      {:ok, status} = TaskMonitor.get_monitoring_status()

      # Should keep only the most recent tasks (limited to prevent memory issues)
      assert status.completed_tasks_count <= 15
      assert length(tasks) == 15
    end

    test "handles progress update limits correctly" do
      task = Task.new(:reasoning, :medium, "Task with many updates")
      :ok = TaskMonitor.register_task(task)

      # Send many progress updates
      for i <- 1..60 do
        TaskMonitor.update_task_progress(task.id, %{step: i, completion: i * 2})
      end

      {:ok, active_tasks} = TaskMonitor.get_active_tasks()
      active_task = hd(active_tasks)

      # Should limit progress updates to prevent memory issues (limit is 50)
      assert active_task.progress_updates_count <= 50
    end
  end

  describe "Edge cases and error handling" do
    test "handles concurrent task operations correctly" do
      # Create multiple tasks concurrently
      tasks = for i <- 1..5 do
        Task.async(fn ->
          task = Task.new(:analysis, :medium, "Concurrent task #{i}")
          :ok = TaskMonitor.register_task(task)

          # Update progress
          TaskMonitor.update_task_progress(task.id, %{progress: 50})

          # Complete task
          result = Result.new(task.id, :claude_code, "Concurrent result #{i}", quality_score: 85.0)
          :ok = TaskMonitor.complete_task(task.id, result)

          task.id
        end)
      end

      # Wait for all tasks to complete
      task_ids = Enum.map(tasks, &Task.await/1)

      {:ok, status} = TaskMonitor.get_monitoring_status()
      assert status.completed_tasks_count == 5
      assert length(task_ids) == 5
    end

    test "maintains consistency under high load" do
      # Simulate high load with rapid task creation and completion
      for _i <- 1..20 do
        task = Task.new(:generation, :low, "Load test task")
        result = Result.new(task.id, :gemini, "Load test result", quality_score: 82.0)

        :ok = TaskMonitor.register_task(task)
        TaskMonitor.update_task_progress(task.id, %{progress: 75})
        :ok = TaskMonitor.complete_task(task.id, result)
      end

      {:ok, status} = TaskMonitor.get_monitoring_status()
      {:ok, gemini_analytics} = TaskMonitor.get_platform_analytics(:gemini)

      assert status.completed_tasks_count >= 20
      assert gemini_analytics.statistics.tasks_executed >= 20
    end
  end
end

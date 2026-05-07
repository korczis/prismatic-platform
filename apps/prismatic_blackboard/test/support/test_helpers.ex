# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Blackboard test helpers — synthetic test data.
defmodule PrismaticBlackboard.TestHelpers do
  @moduledoc """
  Helper functions for PrismaticBlackboard tests.

  Provides utilities for:
  - Creating test frames
  - Generating test data
  - Common test assertions
  - Test setup and teardown
  """

  import ExUnit.Assertions

  @doc """
  Creates a basic test frame with default values.

  ## Examples

      iex> frame = PrismaticBlackboard.TestHelpers.create_test_frame("test-1")
      iex> frame.id
      "test-1"
      iex> frame.type
      "task"
  """
  def create_test_frame(id, opts \\ []) do
    %{
      id: id,
      type: Keyword.get(opts, :type, "task"),
      content: Keyword.get(opts, :content, %{status: "active"}),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: Keyword.get(opts, :created_at, DateTime.utc_now() |> DateTime.truncate(:second))
    }
  end

  @doc """
  Creates a list of test frames.

  ## Examples

      iex> frames = PrismaticBlackboard.TestHelpers.create_test_frames(5)
      iex> length(frames)
      5
  """
  def create_test_frames(count, opts \\ []) do
    for i <- 1..count do
      create_test_frame("test-#{i}", opts)
    end
  end

  @doc """
  Populates a blackboard with test data.

  ## Examples

      {:ok, pid} = PrismaticBlackboard.start_link(name: :test)
      count = PrismaticBlackboard.TestHelpers.populate_blackboard(pid, 100)
      count == 100
  """
  def populate_blackboard(blackboard, count, opts \\ []) do
    frames = create_test_frames(count, opts)

    for frame <- frames do
      PrismaticBlackboard.put(blackboard, frame)
    end

    count
  end

  @doc """
  Waits for a condition to be true or times out.

  ## Examples

      PrismaticBlackboard.TestHelpers.wait_until(fn ->
        stats = PrismaticBlackboard.memory_stats(pid)
        stats.total_count > 0
      end)
  """
  def wait_until(fun, timeout \\ 5000, interval \\ 50) do
    wait_until(fun, timeout, interval, System.monotonic_time(:millisecond))
  end

  defp wait_until(fun, timeout, interval, start_time) do
    if fun.() do
      :ok
    else
      elapsed = System.monotonic_time(:millisecond) - start_time

      if elapsed > timeout do
        {:error, :timeout}
      else
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          interval -> :ok
        end

        wait_until(fun, timeout, interval, start_time)
      end
    end
  end

  @doc """
  Asserts that a blackboard is healthy.
  """
  def assert_healthy(blackboard) do
    health = PrismaticBlackboard.health(blackboard)

    assert health.status in [:healthy, :degraded],
           "Expected blackboard to be healthy, got: #{inspect(health.status)}"

    health
  end

  @doc """
  Asserts that memory stats match expectations.
  """
  def assert_frame_count(blackboard, expected_count) do
    stats = PrismaticBlackboard.memory_stats(blackboard)

    assert stats.total_count == expected_count,
           "Expected #{expected_count} frames, got #{stats.total_count}"
  end

  @doc """
  Generates random frame data for testing.
  """
  def random_frame(id) do
    %{
      id: id,
      type: Enum.random(["task", "investigation", "event", "metric"]),
      content: %{
        value: :rand.uniform(1000),
        status: Enum.random(["active", "pending", "completed", "failed"]),
        priority: Enum.random(["low", "medium", "high", "critical"])
      },
      metadata: %{
        source: Enum.random(["osint", "humint", "sigint", "techint"]),
        tags: Enum.take_random(["urgent", "review", "automated", "scheduled"], 2)
      }
    }
  end

  @doc """
  Creates an investigation frame with realistic data.
  """
  def create_investigation_frame(id, target) do
    %{
      id: id,
      type: "investigation",
      content: %{
        target: target,
        status: "active",
        findings: ["whois", "dns", "ssl_cert"],
        risk_score: :rand.uniform(100)
      },
      metadata: %{
        priority: "high",
        source: "osint",
        created_by: "agent-#{:rand.uniform(100)}"
      }
    }
  end

  @doc """
  Creates a task frame with realistic data.
  """
  def create_task_frame(id, status \\ "pending") do
    %{
      id: id,
      type: "task",
      content: %{
        status: status,
        description: "Test task #{id}",
        assigned_to: "agent-#{:rand.uniform(100)}"
      },
      metadata: %{
        priority: Enum.random(["low", "medium", "high"]),
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @doc """
  Creates a metric frame with realistic data.
  """
  def create_metric_frame(id, value) do
    %{
      id: id,
      type: "metric",
      content: %{
        metric_name: "test_metric",
        value: value,
        unit: "count"
      },
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: "automated"
      }
    }
  end

  @doc """
  Measures execution time of a function.
  """
  def measure_time(fun) do
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    end_time = System.monotonic_time(:microsecond)
    duration_ms = (end_time - start_time) / 1000

    {result, duration_ms}
  end

  @doc """
  Asserts that execution time is within expected range.
  """
  def assert_performance(fun, max_duration_ms) do
    {result, duration_ms} = measure_time(fun)

    assert duration_ms <= max_duration_ms,
           "Expected execution in #{max_duration_ms}ms, took #{duration_ms}ms"

    result
  end
end

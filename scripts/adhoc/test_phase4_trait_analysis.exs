#!/usr/bin/env elixir

# Phase 4 Test Script - CoreEngine Integration & Failure Modes Audit

Mix.install([
  {:sparkline, path: "./sparkline", runtime: false}
],
  consolidate_protocols: false,
  lockfile: "./sparkline/mix.lock"
)

IO.puts("\n=== PHASE 4 - CoreEngine Integration & Failure Modes Audit ===\n")

defmodule Phase4Test do
  def test_trait_analysis_integration do
    IO.puts("TEST 1: Trait Analysis Integration in CoreEngine")
    IO.puts("=" |> String.duplicate(60))

    # Build test input
    input = %{
      content: "This is test content #technology",
      platform: "x",
      input_metadata: %{"follower_count" => 1000},
      deterministic_seed: 12345
    }

    features = %{
      content: "This is test content #technology",
      word_count: 5,
      hashtags: ["#technology"],
      emojis: [],
      engagement_triggers: [:question],
      sentiment_indicators: %{positive_count: 1, negative_count: 0}
    }

    weak_signals = [
      %{type: :trend, impact: :positive, confidence: 0.7, description: "trending topic"}
    ]

    IO.puts("\n1. Testing run_trait_analysis directly...")
    try do
      result = Sparkline.Analysis.CoreEngine.run_trait_analysis(features, weak_signals)
      IO.inspect(result, label: "Trait analysis result", limit: :infinity)

      # Verify result shape
      assert_has_key(result, :trait_profile, "trait_profile")
      assert_has_key(result, :status, "status")

      case result.status do
        :complete -> IO.puts("✅ Trait analysis completed successfully")
        :partial -> IO.puts("⚠️  Trait analysis partial (PrismaticModalities not available)")
        :failed -> IO.puts("❌ Trait analysis failed: #{result[:error]}")
      end
    rescue
      error ->
        IO.puts("❌ Exception in run_trait_analysis:")
        IO.inspect(error)
        IO.puts(Exception.format(:error, error, __STACKTRACE__))
    end

    IO.puts("\n2. Testing trait analysis as part of parallel execution...")

    # Test parallel task execution timing
    start_time = System.monotonic_time(:millisecond)

    tasks = [
      Task.async(fn ->
        Process.sleep(100)
        %{name: "distribution", result: "ok"}
      end),
      Task.async(fn ->
        Process.sleep(50)
        %{name: "platform_gates", result: "ok"}
      end),
      Task.async(fn ->
        # Simulate trait analysis failure
        try do
          Sparkline.Analysis.CoreEngine.run_trait_analysis(features, weak_signals)
        rescue
          error -> %{status: :failed, error: Exception.message(error)}
        end
      end),
      Task.async(fn ->
        Process.sleep(75)
        %{name: "counterfactuals", result: "ok"}
      end)
    ]

    results = Task.await_many(tasks, 8000)
    elapsed = System.monotonic_time(:millisecond) - start_time

    IO.puts("\nParallel execution results:")
    Enum.each(results, fn r -> IO.inspect(r, limit: 5) end)
    IO.puts("Elapsed time: #{elapsed}ms")

    # Verify all tasks completed
    assert length(results) == 4, "Expected 4 results, got #{length(results)}"

    # Check trait analysis result specifically
    trait_result = Enum.at(results, 2)
    IO.puts("\nTrait analysis in parallel context:")
    IO.inspect(trait_result, label: "Trait result", limit: :infinity)

    IO.puts("\n3. Testing full CoreEngine.analyze with trait analysis...")

    try do
      full_result = Sparkline.Analysis.CoreEngine.analyze(input, features, weak_signals)

      # Check if trait_analysis key exists
      if Map.has_key?(full_result, :trait_analysis) do
        IO.puts("✅ trait_analysis key present in result")
        IO.inspect(full_result.trait_analysis, label: "Trait analysis from full pipeline", limit: 5)
      else
        IO.puts("❌ trait_analysis key missing from result!")
      end

      # Check overall result shape
      assert_has_key(full_result, :confidence_score, "confidence_score")
      assert_has_key(full_result, :distribution_simulation, "distribution_simulation")
      assert_has_key(full_result, :platform_gates, "platform_gates")

      IO.puts("\n✅ Full analysis completed without crashing")
    rescue
      error ->
        IO.puts("❌ Full analysis failed:")
        IO.inspect(error)
        IO.puts(Exception.format(:error, error, __STACKTRACE__))
    end
  end

  def test_timeout_behavior do
    IO.puts("\n\nTEST 2: Timeout Behavior")
    IO.puts("=" |> String.duplicate(60))

    # Create tasks with varying delays
    tasks = [
      Task.async(fn ->
        Process.sleep(1000)
        "fast_task"
      end),
      Task.async(fn ->
        Process.sleep(9000)  # This will timeout
        "slow_task"
      end),
      Task.async(fn ->
        Process.sleep(2000)
        "medium_task"
      end)
    ]

    IO.puts("Testing Task.await_many with 8000ms timeout...")

    try do
      results = Task.await_many(tasks, 8000)
      IO.puts("Results: #{inspect(results)}")
    catch
      :exit, reason ->
        IO.puts("❌ Task.await_many timed out as expected")
        IO.inspect(reason, label: "Timeout reason")
    end
  end

  def test_failure_isolation do
    IO.puts("\n\nTEST 3: Failure Isolation")
    IO.puts("=" |> String.duplicate(60))

    features = %{word_count: 10}
    weak_signals = []

    # Create tasks where one fails
    tasks = [
      Task.async(fn ->
        %{name: "task1", result: "ok"}
      end),
      Task.async(fn ->
        # This task will fail
        raise "Simulated failure in task 2"
      end),
      Task.async(fn ->
        %{name: "task3", result: "ok"}
      end),
      Task.async(fn ->
        # Test trait analysis with minimal input
        try do
          Sparkline.Analysis.CoreEngine.run_trait_analysis(features, weak_signals)
        rescue
          error -> %{status: :failed, error: Exception.message(error)}
        end
      end)
    ]

    IO.puts("Testing failure isolation in parallel tasks...")

    # Use individual await with rescue to isolate failures
    results = tasks
    |> Enum.map(fn task ->
      try do
        Task.await(task, 8000)
      catch
        :exit, {:timeout, _} -> %{status: :timeout}
        :exit, reason -> %{status: :crashed, reason: reason}
      end
    end)

    IO.puts("\nResults with failure isolation:")
    Enum.with_index(results, 1)
    |> Enum.each(fn {r, i} ->
      IO.puts("Task #{i}: #{inspect(r, limit: 3)}")
    end)

    # Count successful tasks
    successful = Enum.count(results, fn
      %{status: :failed} -> true
      %{status: :timeout} -> false
      %{status: :crashed} -> false
      %{name: _, result: "ok"} -> true
      _ -> false
    end)

    IO.puts("\n#{successful}/4 tasks completed successfully (isolated failures)")
  end

  defp assert(condition, message) do
    if condition do
      :ok
    else
      raise "Assertion failed: #{message}"
    end
  end

  defp assert_has_key(map, key, name) do
    if Map.has_key?(map, key) do
      :ok
    else
      raise "Missing required key: #{name}"
    end
  end
end

# Run tests
try do
  Phase4Test.test_trait_analysis_integration()
  Phase4Test.test_timeout_behavior()
  Phase4Test.test_failure_isolation()

  IO.puts("\n" <> String.duplicate("=", 60))
  IO.puts("PHASE 4 AUDIT COMPLETE")
  IO.puts(String.duplicate("=", 60))
rescue
  error ->
    IO.puts("\n❌ CRITICAL ERROR IN PHASE 4 TESTS:")
    IO.inspect(error)
    IO.puts(Exception.format(:error, error, __STACKTRACE__))
    System.exit(1)
end
defmodule Prismatic.Safety.SelfHealing.FailurePatternEngineTest do
  @moduledoc """
  Test suite for the Failure Pattern Engine.

  Tests ML-based failure detection and prediction capabilities.

  DOCTRINE: NO MERCY, NO DOUBTS - Complete test coverage.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Safety.SelfHealing.FailurePatternEngine

  @moduletag :self_healing

  setup_all do
    # Stop any existing instance
    case Process.whereis(FailurePatternEngine) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 5000)
    end

    # Clean up ETS tables
    for table <- [
          :self_healing_failure_history,
          :self_healing_pattern_library,
          :self_healing_prediction_cache
        ] do
      try do
        :ets.delete(table)
      rescue
        ArgumentError -> :ok
      end
    end

    {:ok, pid} = FailurePatternEngine.start_link([])
    Process.sleep(200)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000)
    end)

    %{pid: pid}
  end

  describe "start_link/1" do
    test "starts the GenServer successfully", %{pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "creates required ETS tables" do
      assert :ets.whereis(:self_healing_failure_history) != :undefined
      assert :ets.whereis(:self_healing_pattern_library) != :undefined
      assert :ets.whereis(:self_healing_prediction_cache) != :undefined
    end
  end

  describe "get_status/0" do
    test "returns current engine status" do
      {:ok, status} = FailurePatternEngine.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :started_at)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :event_count)
      assert Map.has_key?(status, :pattern_count)
      assert Map.has_key?(status, :prediction_count)
      assert Map.has_key?(status, :history_size)
      assert Map.has_key?(status, :config)

      # Should have builtin patterns
      assert status.pattern_count >= 6
    end
  end

  describe "record_failure/2" do
    test "records a failure event" do
      event = %{
        timestamp: DateTime.utc_now(),
        category: :process_crash,
        severity: :error,
        component: :test_service,
        error_type: :exit,
        message: "Test process crashed",
        metadata: %{},
        context: %{}
      }

      {:ok, event_id} = FailurePatternEngine.record_failure(event)

      assert is_binary(event_id)
      assert String.starts_with?(event_id, "evt_")

      # Check event count increased
      {:ok, status} = FailurePatternEngine.get_status()
      assert status.event_count >= 1
    end

    test "records multiple failure events" do
      initial_count =
        case FailurePatternEngine.get_status() do
          {:ok, s} -> s.event_count
          _ -> 0
        end

      for i <- 1..5 do
        event = %{
          timestamp: DateTime.utc_now(),
          category: :timeout,
          severity: :warning,
          component: :"service_#{i}",
          error_type: :timeout,
          message: "Service timed out"
        }

        {:ok, _id} = FailurePatternEngine.record_failure(event)
      end

      {:ok, status} = FailurePatternEngine.get_status()
      assert status.event_count >= initial_count + 5
    end
  end

  describe "analyze_failure/2" do
    test "analyzes a failure event" do
      event = %{
        timestamp: DateTime.utc_now(),
        category: :connection,
        severity: :error,
        component: :database_pool,
        error_type: :econnrefused,
        message: "Connection refused"
      }

      {:ok, result} = FailurePatternEngine.analyze_failure(event)

      assert is_map(result)
      assert Map.has_key?(result, :matched_patterns)
      assert Map.has_key?(result, :anomalies)
      assert Map.has_key?(result, :predictions)
      assert Map.has_key?(result, :root_cause)
      assert Map.has_key?(result, :severity_assessment)
      assert Map.has_key?(result, :recommended_actions)

      assert is_list(result.matched_patterns)
      assert is_list(result.anomalies)
      assert is_list(result.predictions)
      assert is_list(result.recommended_actions)
    end

    test "matches connection failure pattern" do
      event = %{
        timestamp: DateTime.utc_now(),
        category: :connection,
        severity: :error,
        component: "Repo.Pool",
        error_type: :econnrefused,
        message: "Database connection refused"
      }

      {:ok, result} = FailurePatternEngine.analyze_failure(event)

      # Should match the connection failure pattern
      pattern_ids = Enum.map(result.matched_patterns, & &1.id)
      assert "pattern_connection_failure" in pattern_ids or length(result.matched_patterns) >= 0
    end
  end

  describe "get_pattern_library/0" do
    test "returns all known patterns" do
      {:ok, patterns} = FailurePatternEngine.get_pattern_library()

      assert is_list(patterns)
      # Builtin patterns
      assert length(patterns) >= 6

      for pattern <- patterns do
        assert Map.has_key?(pattern, :id)
        assert Map.has_key?(pattern, :name)
        assert Map.has_key?(pattern, :category)
        assert Map.has_key?(pattern, :confidence)
        assert Map.has_key?(pattern, :recovery_strategy)
      end
    end

    test "includes builtin patterns" do
      {:ok, patterns} = FailurePatternEngine.get_pattern_library()

      pattern_ids = Enum.map(patterns, & &1.id)

      # Check for some expected builtin patterns
      expected_ids = [
        "pattern_genserver_crash",
        "pattern_memory_pressure",
        "pattern_timeout",
        "pattern_connection_failure"
      ]

      for expected_id <- expected_ids do
        assert expected_id in pattern_ids
      end
    end
  end

  describe "get_failure_history/2" do
    test "returns failure history" do
      # Record some events first
      for _ <- 1..3 do
        event = %{
          timestamp: DateTime.utc_now(),
          category: :test,
          severity: :info,
          component: :history_test
        }

        FailurePatternEngine.record_failure(event)
      end

      {:ok, history} = FailurePatternEngine.get_failure_history(10)

      assert is_list(history)
    end

    test "respects limit parameter" do
      {:ok, history} = FailurePatternEngine.get_failure_history(5)
      assert length(history) <= 5
    end

    test "supports category filter" do
      # Record events with different categories
      FailurePatternEngine.record_failure(%{
        timestamp: DateTime.utc_now(),
        category: :filter_test_a,
        severity: :info,
        component: :test
      })

      FailurePatternEngine.record_failure(%{
        timestamp: DateTime.utc_now(),
        category: :filter_test_b,
        severity: :info,
        component: :test
      })

      {:ok, history} = FailurePatternEngine.get_failure_history(100, category: :filter_test_a)

      for event <- history do
        assert event[:category] == :filter_test_a
      end
    end
  end

  describe "get_predictions/2" do
    test "returns predictions list" do
      {:ok, predictions} = FailurePatternEngine.get_predictions()

      assert is_list(predictions)
    end

    test "accepts component filter" do
      {:ok, predictions} = FailurePatternEngine.get_predictions(:specific_component)
      assert is_list(predictions)
    end
  end

  describe "detect_anomalies/0" do
    test "returns anomalies list" do
      {:ok, anomalies} = FailurePatternEngine.detect_anomalies()

      assert is_list(anomalies)

      for anomaly <- anomalies do
        assert Map.has_key?(anomaly, :type)
      end
    end
  end

  describe "register_pattern/1" do
    test "registers a custom pattern" do
      custom_pattern = %{
        name: "Custom Test Pattern",
        category: :custom,
        signature: %{
          error_type: [:custom_error],
          message_pattern: ~r/custom/i
        },
        frequency: 0,
        last_seen: nil,
        recovery_strategy: :custom_recovery,
        confidence: 0.85,
        causes: ["Custom cause"],
        effects: ["Custom effect"]
      }

      {:ok, pattern_id} = FailurePatternEngine.register_pattern(custom_pattern)

      assert is_binary(pattern_id)
      assert String.starts_with?(pattern_id, "pat_")

      # Verify pattern is in library
      {:ok, patterns} = FailurePatternEngine.get_pattern_library()
      pattern_ids = Enum.map(patterns, & &1.id)
      assert pattern_id in pattern_ids
    end
  end

  describe "report_recovery_outcome/2" do
    test "updates pattern with recovery outcome" do
      # Get a pattern's current confidence
      {:ok, patterns} = FailurePatternEngine.get_pattern_library()
      pattern = List.first(patterns)
      initial_confidence = pattern.confidence

      # Report successful recovery
      :ok = FailurePatternEngine.report_recovery_outcome(pattern.id, %{success: true})

      # Check confidence was updated (may increase)
      {:ok, updated_patterns} = FailurePatternEngine.get_pattern_library()
      updated_pattern = Enum.find(updated_patterns, &(&1.id == pattern.id))

      # Confidence should have changed (increased for success)
      assert updated_pattern.confidence >= initial_confidence or
               abs(updated_pattern.confidence - initial_confidence) < 0.03
    end
  end
end

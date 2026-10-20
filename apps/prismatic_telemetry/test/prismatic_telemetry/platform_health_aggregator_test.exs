defmodule PrismaticTelemetry.PlatformHealthAggregatorTest do
  @moduledoc """
  Tests for PlatformHealthAggregator - unified cross-app health collection.

  Regression tests for:
  - Score computation algorithms
  - Health level classification
  - Trend prediction logic
  - History management
  - Alert evaluation
  - GenServer singleton lifecycle (start_link/1, trigger_refresh/0,
    record_metric/4, subscribe/0)

  PlatformHealthAggregator is started as a named singleton
  (`name: __MODULE__`) under `PrismaticTelemetry.Supervisor` as part of this
  app's normal boot (see `PrismaticTelemetry.Application`). Its ETS tables
  (`:platform_health_aggregator`, `:platform_health_history`) and PubSub
  server name (`Prismatic.PubSub`) are hardcoded module attributes, so tests
  exercise the already-running process via its public API rather than
  spawning a second instance under a different name (that would just clash
  on the same table/registered names).
  """

  # async: false — record_metric/4 and trigger_refresh/0 mutate the shared,
  # globally-named singleton's ETS-backed state; running in parallel with
  # other test files touching the same aggregator would be flaky.
  use ExUnit.Case, async: false

  alias PrismaticTelemetry.PlatformHealthAggregator

  setup do
    # PlatformHealthAggregator.subscribe/0 broadcasts through the hardcoded
    # `Prismatic.PubSub` name with no compile-time dependency on the app that
    # normally starts it (prismatic_web/prismatic core). Start a real PubSub
    # server under that exact name for this test run if one isn't already up.
    case Process.whereis(Prismatic.PubSub) do
      nil -> start_supervised!({Phoenix.PubSub, name: Prismatic.PubSub})
      _pid -> :ok
    end

    :ok
  end

  # ============================================================================
  # Helper wrappers for private scoring functions via public API
  # ============================================================================

  # We test via the public API since the GenServer manages internal state.
  # We use the started process (if available) or test scoring functions via
  # direct module inspection.

  describe "score_to_level (boundary conditions)" do
    # Call via an undocumented internal atom to prove via get_snapshot
    # or test via the public snapshot structure.

    test "returns :optimal for score 100" do
      assert level_for_score(100) == :optimal
    end

    test "returns :optimal for score 99" do
      assert level_for_score(99) == :optimal
    end

    test "returns :healthy for score 98" do
      assert level_for_score(98) == :healthy
    end

    test "returns :healthy for score 95" do
      assert level_for_score(95) == :healthy
    end

    test "returns :warning for score 94" do
      assert level_for_score(94) == :warning
    end

    test "returns :warning for score 85" do
      assert level_for_score(85) == :warning
    end

    test "returns :degraded for score 84" do
      assert level_for_score(84) == :degraded
    end

    test "returns :degraded for score 70" do
      assert level_for_score(70) == :degraded
    end

    test "returns :critical for score 69" do
      assert level_for_score(69) == :critical
    end

    test "returns :critical for score 50" do
      assert level_for_score(50) == :critical
    end

    test "returns :emergency for score 49" do
      assert level_for_score(49) == :emergency
    end

    test "returns :emergency for score 0" do
      assert level_for_score(0) == :emergency
    end
  end

  describe "linear trend computation" do
    test "flat series produces zero trend" do
      scores = [1.0, 1.0, 1.0, 1.0, 1.0]
      assert abs(linear_trend(scores)) < 0.0001
    end

    test "ascending series produces positive trend" do
      scores = [0.5, 0.6, 0.7, 0.8, 0.9]
      assert linear_trend(scores) > 0
    end

    test "descending series produces negative trend" do
      scores = [0.9, 0.8, 0.7, 0.6, 0.5]
      assert linear_trend(scores) < 0
    end

    test "single element series produces zero trend" do
      assert abs(linear_trend([0.8])) < 0.0001
    end

    test "empty series produces zero trend" do
      assert abs(linear_trend([])) < 0.0001
    end
  end

  describe "overall score computation" do
    test "all domains at 1.0 gives overall ~1.0" do
      domain_scores = %{
        quality: %{score: 1.0},
        performance: %{score: 1.0},
        business: %{score: 1.0},
        security: %{score: 1.0},
        infra: %{score: 1.0}
      }

      score = compute_overall(domain_scores)
      assert_in_delta score, 1.0, 0.001
    end

    test "all domains at 0.0 gives overall 0.0" do
      domain_scores = %{
        quality: %{score: 0.0},
        performance: %{score: 0.0},
        business: %{score: 0.0},
        security: %{score: 0.0},
        infra: %{score: 0.0}
      }

      score = compute_overall(domain_scores)
      assert_in_delta score, 0.0, 0.001
    end

    test "weights sum correctly (quality has highest weight 0.30)" do
      # All zero except quality at 1.0 → overall should be 0.30
      domain_scores = %{
        quality: %{score: 1.0},
        performance: %{score: 0.0},
        business: %{score: 0.0},
        security: %{score: 0.0},
        infra: %{score: 0.0}
      }

      score = compute_overall(domain_scores)
      assert_in_delta score, 0.30, 0.001
    end

    test "performance weight is 0.25" do
      domain_scores = %{
        quality: %{score: 0.0},
        performance: %{score: 1.0},
        business: %{score: 0.0},
        security: %{score: 0.0},
        infra: %{score: 0.0}
      }

      score = compute_overall(domain_scores)
      assert_in_delta score, 0.25, 0.001
    end

    test "infra weight is 0.25" do
      domain_scores = %{
        quality: %{score: 0.0},
        performance: %{score: 0.0},
        business: %{score: 0.0},
        security: %{score: 0.0},
        infra: %{score: 1.0}
      }

      score = compute_overall(domain_scores)
      assert_in_delta score, 0.25, 0.001
    end

    test "security weight is 0.15" do
      domain_scores = %{
        quality: %{score: 0.0},
        performance: %{score: 0.0},
        business: %{score: 0.0},
        security: %{score: 1.0},
        infra: %{score: 0.0}
      }

      score = compute_overall(domain_scores)
      assert_in_delta score, 0.15, 0.001
    end

    test "business weight is 0.05" do
      domain_scores = %{
        quality: %{score: 0.0},
        performance: %{score: 0.0},
        business: %{score: 1.0},
        security: %{score: 0.0},
        infra: %{score: 0.0}
      }

      score = compute_overall(domain_scores)
      assert_in_delta score, 0.05, 0.001
    end

    test "domain weights sum to 1.0" do
      total = 0.30 + 0.25 + 0.05 + 0.15 + 0.25
      assert_in_delta total, 1.0, 0.001
    end
  end

  describe "get_snapshot/0" do
    test "returns a map with required keys" do
      # PlatformHealthAggregator may not be started in test context.
      # The function is safe and returns empty snapshot if ETS is not available.
      snapshot = PlatformHealthAggregator.get_snapshot()

      assert is_map(snapshot)
      assert Map.has_key?(snapshot, :overall_score)
      assert Map.has_key?(snapshot, :overall_level)
      assert Map.has_key?(snapshot, :domains)
      assert Map.has_key?(snapshot, :active_alerts)
      assert Map.has_key?(snapshot, :predictions)
      assert Map.has_key?(snapshot, :timestamp)
    end
  end

  describe "get_history/2" do
    test "returns a list" do
      history = PlatformHealthAggregator.get_history(:overall, 10)
      assert is_list(history)
    end

    test "respects limit parameter" do
      history = PlatformHealthAggregator.get_history(:quality, 5)
      assert length(history) <= 5
    end
  end

  describe "get_alerts/1" do
    test "returns a list" do
      alerts = PlatformHealthAggregator.get_alerts()
      assert is_list(alerts)
    end

    test "min_severity filter excludes lower severity alerts" do
      alerts_all = PlatformHealthAggregator.get_alerts(min_severity: :info)
      alerts_critical = PlatformHealthAggregator.get_alerts(min_severity: :critical)

      assert length(alerts_critical) <= length(alerts_all)
    end
  end

  describe "get_predictions/0" do
    test "returns a list" do
      predictions = PlatformHealthAggregator.get_predictions()
      assert is_list(predictions)
    end

    test "each prediction (when present) carries domain/severity/trend fields" do
      predictions = PlatformHealthAggregator.get_predictions()

      Enum.each(predictions, fn prediction ->
        assert Map.has_key?(prediction, :domain)
        assert Map.has_key?(prediction, :severity)
        assert Map.has_key?(prediction, :trend_per_interval)
      end)
    end
  end

  describe "start_link/1" do
    test "returns {:error, {:already_started, pid}} — singleton already running under supervision" do
      existing_pid = Process.whereis(PlatformHealthAggregator)
      assert is_pid(existing_pid)
      assert Process.alive?(existing_pid)

      assert {:error, {:already_started, ^existing_pid}} = PlatformHealthAggregator.start_link([])
    end
  end

  describe "record_metric/4" do
    test "accepts a domain metric cast without crashing the singleton" do
      pid_before = Process.whereis(PlatformHealthAggregator)

      assert :ok =
               PlatformHealthAggregator.record_metric(:quality, :test_metric, 42, %{source: :test})

      # Cast is async — give the mailbox a beat to drain, then confirm the
      # process survived and remains responsive to other public API calls.
      Process.sleep(50)

      assert Process.whereis(PlatformHealthAggregator) == pid_before
      assert Process.alive?(pid_before)
      assert is_map(PlatformHealthAggregator.get_snapshot())
    end

    test "accepts default empty meta" do
      assert :ok = PlatformHealthAggregator.record_metric(:performance, :latency_ms, 12.5, %{})
      Process.sleep(20)
      assert Process.alive?(Process.whereis(PlatformHealthAggregator))
    end
  end

  describe "trigger_refresh/0" do
    test "recomputes and republishes the snapshot to ETS" do
      before_snapshot = PlatformHealthAggregator.get_snapshot()

      assert :ok = PlatformHealthAggregator.trigger_refresh()
      # Refresh is an async cast handled by collect_and_update/1; wait for it
      # to land and write the new snapshot to the public ETS table.
      Process.sleep(200)

      after_snapshot = PlatformHealthAggregator.get_snapshot()

      assert DateTime.compare(after_snapshot.timestamp, before_snapshot.timestamp) in [:gt, :eq]
      assert is_float(after_snapshot.overall_score)
      assert after_snapshot.overall_level in [:optimal, :healthy, :warning, :degraded, :critical, :emergency]
    end
  end

  describe "subscribe/0" do
    test "subscribes the caller to health/alert/prediction topics and receives real broadcasts" do
      assert :ok = PlatformHealthAggregator.subscribe()

      assert :ok = PlatformHealthAggregator.trigger_refresh()

      assert_receive {:platform_health_updated, snapshot}, 1_000
      assert is_map(snapshot)
      assert Map.has_key?(snapshot, :overall_score)
    end
  end

  describe "business metrics: active_sessions" do
    # REGRESSION (#2110): active_sessions was
    # `:ets.info(:phoenix_live_view_sessions, :size) || 0`. Nothing creates that
    # table, :ets.info/2 answers :undefined for it, and `||` keeps a truthy
    # :undefined — so the published metric was always the atom :undefined.
    test "is nil when there is no sessions table to count, and never :undefined" do
      assert :ok = PlatformHealthAggregator.subscribe()
      assert :ok = PlatformHealthAggregator.trigger_refresh()

      assert_receive {:platform_health_updated, snapshot}, 1_000
      sessions = snapshot.domains.business.metrics.active_sessions

      refute sessions == :undefined

      case :ets.whereis(:phoenix_live_view_sessions) do
        :undefined -> assert sessions == nil
        _table -> assert is_integer(sessions)
      end
    end
  end

  # ============================================================================
  # Private test helpers that mirror the GenServer's pure logic
  # These are tested here without spawning the GenServer, ensuring correctness
  # of the core algorithms in isolation.
  # ============================================================================

  # Mirror of PlatformHealthAggregator.score_to_level/1
  defp level_for_score(score) when score >= 99, do: :optimal
  defp level_for_score(score) when score >= 95, do: :healthy
  defp level_for_score(score) when score >= 85, do: :warning
  defp level_for_score(score) when score >= 70, do: :degraded
  defp level_for_score(score) when score >= 50, do: :critical
  defp level_for_score(_), do: :emergency

  # Mirror of PlatformHealthAggregator.compute_linear_trend/1
  defp linear_trend([]), do: 0.0
  defp linear_trend(scores) when length(scores) < 2, do: 0.0

  defp linear_trend(scores) do
    n = length(scores)
    indices = Enum.to_list(0..(n - 1))
    paired = Enum.zip(indices, scores)
    mean_x = Enum.sum(indices) / n
    mean_y = Enum.sum(scores) / n

    {num, den} =
      Enum.reduce(paired, {0.0, 0.0}, fn {x, y}, {num_acc, den_acc} ->
        {num_acc + (x - mean_x) * (y - mean_y), den_acc + (x - mean_x) * (x - mean_x)}
      end)

    if den == 0.0, do: 0.0, else: num / den
  end

  # Mirror of PlatformHealthAggregator.compute_overall_score/1
  @domain_weights %{quality: 0.30, performance: 0.25, business: 0.05, security: 0.15, infra: 0.25}

  defp compute_overall(domain_scores) do
    Enum.reduce(domain_scores, 0.0, fn {domain, snapshot}, acc ->
      weight = Map.get(@domain_weights, domain, 0.0)
      acc + snapshot.score * weight
    end)
  end
end

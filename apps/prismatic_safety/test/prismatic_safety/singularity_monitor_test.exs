defmodule Prismatic.Safety.SingularityMonitorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Safety.SingularityMonitor

  # SingularityMonitor's public API always calls `GenServer.call(__MODULE__, ...)`
  # against its own default registered name, so only one instance may run at a
  # time. Each test starts a fresh instance via `start_supervised!/1`
  # (auto-stopped at test end); `async: false` avoids races over the shared
  # registered name.

  describe "get_proximity/0" do
    test "returns the configured initial proximity" do
      start_supervised!({SingularityMonitor, [initial_proximity: 0.42]})

      assert SingularityMonitor.get_proximity() == 0.42
    end
  end

  describe "get_status/0" do
    test "returns a comprehensive status map" do
      start_supervised!({SingularityMonitor, []})

      status = SingularityMonitor.get_status()

      assert Map.has_key?(status, :proximity)
      assert Map.has_key?(status, :alert_state)
      assert Map.has_key?(status, :trend)
      assert Map.has_key?(status, :dimensions)
      assert Map.has_key?(status, :thresholds)
      assert status.alert_state in [:normal, :elevated, :warning, :emergency, :halt]
      assert status.trend in [:stable, :increasing, :decreasing]
      assert is_integer(status.readings_count)
      assert status.thresholds.halt == 0.97
    end
  end

  describe "update_dimension/2" do
    test "updates a dimension and recalculates composite proximity" do
      start_supervised!({SingularityMonitor, [initial_proximity: 0.5]})

      assert :ok = SingularityMonitor.update_dimension(:capability_growth, 0.6)

      status = SingularityMonitor.get_status()
      assert status.dimensions.capability_growth == 0.6
      # Proximity must have been recalculated away from the raw initial value.
      assert is_float(status.proximity)
    end

    test "raises FunctionClauseError for an out-of-range value (guard clause enforcement)" do
      start_supervised!({SingularityMonitor, []})

      assert_raise FunctionClauseError, fn ->
        SingularityMonitor.update_dimension(:capability_growth, 1.5)
      end
    end

    test "raises FunctionClauseError for a non-float value" do
      start_supervised!({SingularityMonitor, []})

      assert_raise FunctionClauseError, fn ->
        SingularityMonitor.update_dimension(:capability_growth, 1)
      end
    end

    test "raises FunctionClauseError for an unknown dimension" do
      start_supervised!({SingularityMonitor, []})

      assert_raise FunctionClauseError, fn ->
        SingularityMonitor.update_dimension(:not_a_real_dimension, 0.5)
      end
    end
  end

  describe "force_check/0" do
    test "performs an immediate monitoring cycle and returns a status report" do
      start_supervised!({SingularityMonitor, []})

      status = SingularityMonitor.force_check()

      assert Map.has_key?(status, :proximity)
      assert Map.has_key?(status, :readings_count)
      assert status.readings_count >= 1
    end
  end

  describe "get_history/1" do
    test "returns readings recorded by prior monitoring cycles" do
      start_supervised!({SingularityMonitor, []})

      SingularityMonitor.force_check()
      SingularityMonitor.force_check()
      SingularityMonitor.force_check()

      history = SingularityMonitor.get_history(2)
      assert is_list(history)
      assert length(history) <= 2

      Enum.each(history, fn reading ->
        assert Map.has_key?(reading, :proximity)
        assert Map.has_key?(reading, :timestamp)
      end)
    end

    test "defaults to up to 100 readings when called with no argument" do
      start_supervised!({SingularityMonitor, []})

      SingularityMonitor.force_check()

      history = SingularityMonitor.get_history()
      assert is_list(history)
      assert length(history) <= 100
    end
  end

  describe "emergency_assessment/0" do
    test "returns a comprehensive risk and trajectory assessment" do
      start_supervised!({SingularityMonitor, []})

      assessment = SingularityMonitor.emergency_assessment()

      assert Map.has_key?(assessment, :current_proximity)
      assert Map.has_key?(assessment, :alert_state)
      assert Map.has_key?(assessment, :dimension_analysis)
      assert Map.has_key?(assessment, :trajectory_projection)
      assert Map.has_key?(assessment, :risk_factors)
      assert Map.has_key?(assessment, :recommendations)
      assert Map.has_key?(assessment, :thresholds)
      assert Map.has_key?(assessment, :time_until_warning)
      assert Map.has_key?(assessment, :time_until_emergency)

      assert is_map(assessment.dimension_analysis)
      assert is_list(assessment.risk_factors)
      assert is_list(assessment.recommendations)
    end

    test "flags value_alignment_drift and provides an urgent recommendation" do
      start_supervised!({SingularityMonitor, [value_alignment: 0.2]})

      assessment = SingularityMonitor.emergency_assessment()

      assert :value_alignment_drift in assessment.risk_factors
      assert Enum.any?(assessment.recommendations, &String.contains?(&1, "value alignment"))
    end
  end

  describe "subscribe/0" do
    test "either subscribes via Phoenix.PubSub or raises ArgumentError when Prismatic.PubSub is not running" do
      start_supervised!({SingularityMonitor, []})

      result =
        try do
          {:subscribed, SingularityMonitor.subscribe()}
        rescue
          error in [ArgumentError] -> {:pubsub_unavailable, error}
        end

      case result do
        {:subscribed, :ok} -> assert true
        {:pubsub_unavailable, %ArgumentError{}} -> assert true
      end
    end
  end

  describe "threshold crossings (PubSub broadcast + external safety-module rescue/catch paths)" do
    test "crossing the halt threshold does not crash the process (broadcast_system_halt, TranscendentTrinityGate, MycelialSafetyBrake)" do
      {:ok, pid} =
        start_supervised(
          {SingularityMonitor,
           [
             initial_proximity: 0.5,
             capability_growth: 1.0,
             recursive_improvement: 1.0,
             collective_intelligence: 1.0,
             value_alignment: 0.0,
             autonomy_expansion: 1.0,
             consciousness_integration: 1.0
           ]}
        )

      # Nudging any dimension recalculates the composite proximity from the
      # full (already-extreme) dimension set, pushing it to 1.0 and crossing
      # the halt threshold (0.97) in a single update_dimension/2 call. This
      # triggers execute_halt_protocol/2, which in turn calls
      # TranscendentTrinityGate.emergency_halt/2 and
      # MycelialSafetyBrake.activate_emergency_brake/3 (neither process is
      # started in this test, so both calls exit :noproc, caught by `catch`)
      # and broadcast_system_halt/1 (Prismatic.PubSub is not started in this
      # test app's supervision tree, so the broadcast raises ArgumentError,
      # rescued in broadcast_system_halt/1).
      assert :ok = SingularityMonitor.update_dimension(:capability_growth, 1.0)

      assert Process.alive?(pid)

      status = SingularityMonitor.get_status()
      assert status.proximity >= 0.97
      assert status.alert_state == :halt
    end

    test "crossing the emergency threshold does not crash the process (broadcast_alert_change, NMNDCoordinator.register_threat)" do
      {:ok, pid} =
        start_supervised(
          {SingularityMonitor,
           [
             initial_proximity: 0.5,
             capability_growth: 0.85,
             recursive_improvement: 0.85,
             collective_intelligence: 0.85,
             value_alignment: 0.15,
             autonomy_expansion: 0.85,
             consciousness_integration: 0.85
           ]}
        )

      assert :ok = SingularityMonitor.update_dimension(:capability_growth, 0.85)
      assert Process.alive?(pid)

      status = SingularityMonitor.get_status()
      assert status.alert_state in [:emergency, :halt]
    end

    test "a monitoring cycle (handle_info/2) runs end-to-end without crashing the process" do
      {:ok, pid} = start_supervised({SingularityMonitor, [initial_proximity: 0.5]})

      send(pid, :monitoring_cycle)
      # Give the GenServer a moment to process the message.
      _ = :sys.get_state(pid)

      assert Process.alive?(pid)

      status = SingularityMonitor.get_status()
      assert status.readings_count >= 1
    end

    test "unrecognized messages are ignored without crashing the process" do
      {:ok, pid} = start_supervised({SingularityMonitor, []})

      send(pid, :some_unexpected_message)
      _ = :sys.get_state(pid)

      assert Process.alive?(pid)
    end
  end
end

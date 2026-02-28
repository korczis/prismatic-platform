defmodule Prismatic.Transcendence.QualityFloorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Transcendence.QualityFloor

  require Logger

  @moduletag :quality_floor

  describe "validate_pre_transcendence/0" do
    test "returns :proceed when quality is at floor" do
      # Mock QualityGuardian to return floor quality
      with_mock_quality_guardian(100.0) do
        assert {:ok, :proceed} = QualityFloor.validate_pre_transcendence()
      end
    end

    test "returns :proceed when quality is above floor" do
      with_mock_quality_guardian(100.0) do
        assert {:ok, :proceed} = QualityFloor.validate_pre_transcendence()
      end
    end

    test "blocks when quality is below floor" do
      with_mock_quality_guardian(99.5) do
        assert {:error, {:quality_below_floor, 99.5, 100.0}} =
                 QualityFloor.validate_pre_transcendence()
      end
    end

    test "blocks when quality check fails" do
      with_mock_quality_guardian_error(:timeout) do
        assert {:error, {:quality_check_failed, :timeout}} =
                 QualityFloor.validate_pre_transcendence()
      end
    end
  end

  describe "validate_post_transcendence/1" do
    test "verifies when quality maintained at floor" do
      transcendence_result = %{baseline_quality: 100.0}

      with_mock_quality_guardian(100.0) do
        assert {:ok, :verified} = QualityFloor.validate_post_transcendence(transcendence_result)
      end
    end

    test "verifies and logs improvement when quality increased" do
      transcendence_result = %{baseline_quality: 99.8}

      with_mock_quality_guardian(100.0) do
        log_output =
          capture_log(fn ->
            assert {:ok, :verified} =
                     QualityFloor.validate_post_transcendence(transcendence_result)
          end)

        assert log_output =~ "QUALITY IMPROVED: 99.8 → 100.0"
      end
    end

    test "triggers rollback when quality degraded" do
      transcendence_result = %{baseline_quality: 100.0}

      with_mock_quality_guardian(95.0) do
        assert {:rollback, {:quality_degradation, 95.0, 100.0, ^transcendence_result}} =
                 QualityFloor.validate_post_transcendence(transcendence_result)
      end
    end

    test "triggers rollback when quality check fails" do
      transcendence_result = %{baseline_quality: 100.0}

      with_mock_quality_guardian_error(:network_error) do
        assert {:rollback, {:quality_check_failed, :network_error}} =
                 QualityFloor.validate_post_transcendence(transcendence_result)
      end
    end

    test "emits telemetry for quality degradation" do
      transcendence_result = %{baseline_quality: 100.0}

      # Capture telemetry events
      events =
        capture_telemetry_events([:prismatic, :transcendence, :quality_degraded], fn ->
          with_mock_quality_guardian(95.0) do
            QualityFloor.validate_post_transcendence(transcendence_result)
          end
        end)

      assert [event] = events
      assert event.measurements.score == 95.0
      assert event.measurements.floor == 100.0
      assert event.metadata.transcendence_result == transcendence_result
    end
  end

  describe "monitor_quality_during_transcendence/1" do
    setup do
      {:ok, transcendence_ref: make_ref()}
    end

    test "continues when quality is at floor", %{transcendence_ref: ref} do
      with_mock_quality_guardian(100.0) do
        assert :continue = QualityFloor.monitor_quality_during_transcendence(ref)
      end
    end

    test "continues when quality is above floor", %{transcendence_ref: ref} do
      with_mock_quality_guardian(100.0) do
        assert :continue = QualityFloor.monitor_quality_during_transcendence(ref)
      end
    end

    test "continues with warning when below warning threshold", %{transcendence_ref: ref} do
      with_mock_quality_guardian(98.0) do
        log_output =
          capture_log(fn ->
            assert :continue = QualityFloor.monitor_quality_during_transcendence(ref)
          end)

        assert log_output =~ "WARNING: Score 98.0 below warning threshold (99.0)"
      end
    end

    test "aborts when below critical threshold", %{transcendence_ref: ref} do
      with_mock_quality_guardian(90.0) do
        log_output =
          capture_log(fn ->
            assert :abort = QualityFloor.monitor_quality_during_transcendence(ref)
          end)

        assert log_output =~ "EMERGENCY: Score 90.0 below critical threshold (95.0) - ABORTING"
      end
    end

    test "aborts when quality check fails", %{transcendence_ref: ref} do
      with_mock_quality_guardian_error(:connection_lost) do
        log_output =
          capture_log(fn ->
            assert :abort = QualityFloor.monitor_quality_during_transcendence(ref)
          end)

        assert log_output =~ "EMERGENCY: Quality check failed during monitoring"
      end
    end

    test "emits warning telemetry when below warning threshold", %{transcendence_ref: ref} do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :quality_warning], fn ->
          with_mock_quality_guardian(98.5) do
            QualityFloor.monitor_quality_during_transcendence(ref)
          end
        end)

      assert [event] = events
      assert event.measurements.score == 98.5
      assert event.measurements.threshold == 99.0
      assert event.metadata.transcendence_ref == ref
    end

    test "emits emergency telemetry when aborting", %{transcendence_ref: ref} do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :emergency_abort], fn ->
          with_mock_quality_guardian(90.0) do
            QualityFloor.monitor_quality_during_transcendence(ref)
          end
        end)

      assert [event] = events
      assert event.measurements.score == 90.0
      assert event.measurements.threshold == 95.0
      assert event.metadata.transcendence_ref == ref
    end
  end

  describe "get_quality_trend/1" do
    test "returns trend analysis with sufficient history" do
      history = [100.0, 99.8, 99.9, 99.7, 99.5, 99.6]

      with_mock_quality_history(history) do
        assert {:ok, trend_data} = QualityFloor.get_quality_trend()

        assert trend_data.current_score == 100.0
        assert trend_data.trend in [:improving, :stable, :declining, :fluctuating]

        assert trend_data.recommendation in [
                 :excellent_time_for_transcendence,
                 :proceed_with_confidence,
                 :proceed_with_caution,
                 :wait_for_stabilization,
                 :proceed_with_monitoring
               ]

        assert length(trend_data.history) == 6
      end
    end

    test "returns insufficient data for short history" do
      history = [100.0]

      with_mock_quality_history(history) do
        assert {:ok, trend_data} = QualityFloor.get_quality_trend()

        assert trend_data.current_score == 100.0
        assert trend_data.trend == :insufficient_data
        assert trend_data.recommendation == :proceed_with_caution
      end
    end

    test "identifies improving trend" do
      # Recent average higher than older average
      history = [100.0, 99.9, 99.8, 99.2, 99.1, 99.0]

      with_mock_quality_history(history) do
        assert {:ok, trend_data} = QualityFloor.get_quality_trend()

        assert trend_data.trend == :improving
        assert trend_data.recommendation == :excellent_time_for_transcendence
      end
    end

    test "identifies declining trend" do
      # Recent average lower than older average
      history = [99.0, 99.1, 99.2, 99.8, 99.9, 100.0]

      with_mock_quality_history(history) do
        assert {:ok, trend_data} = QualityFloor.get_quality_trend()

        assert trend_data.trend == :declining
        assert trend_data.recommendation == :wait_for_stabilization
      end
    end

    test "identifies stable trend" do
      # Recent and older averages very similar
      history = [99.9, 100.0, 99.9, 100.0, 99.9, 100.0]

      with_mock_quality_history(history) do
        assert {:ok, trend_data} = QualityFloor.get_quality_trend()

        assert trend_data.trend == :stable
        assert trend_data.recommendation == :proceed_with_confidence
      end
    end

    test "respects custom history size" do
      history = List.duplicate(100.0, 20)

      with_mock_quality_history(history) do
        assert {:ok, trend_data} = QualityFloor.get_quality_trend(history_size: 15)

        # Should only consider first 15 items
        assert length(trend_data.history) == 15
      end
    end

    test "handles history error gracefully" do
      with_mock_quality_history_error(:database_unavailable) do
        assert {:error, {:history_error, :database_unavailable}} =
                 QualityFloor.get_quality_trend()
      end
    end
  end

  describe "force_quality_recalculation/0" do
    test "forces recalculation and returns new score" do
      with_mock_force_quality_check(100.0) do
        log_output =
          capture_log(fn ->
            assert {:ok, 100.0} = QualityFloor.force_quality_recalculation()
          end)

        assert log_output =~ "Forcing quality recalculation"
        assert log_output =~ "Quality recalculated: 100.0/100"
      end
    end

    test "handles recalculation failure" do
      with_mock_force_quality_check_error(RuntimeError.exception("calculation failed")) do
        assert {:error, {:recalculation_failed, %RuntimeError{}}} =
                 QualityFloor.force_quality_recalculation()
      end
    end
  end

  describe "get_floor_status/0" do
    test "returns complete status information" do
      with_mock_quality_guardian(100.0) do
        status = QualityFloor.get_floor_status()

        assert status.quality_floor == 100.0
        assert status.warning_threshold == 99.0
        assert status.critical_threshold == 95.0
        assert status.monitoring_interval_ms == 100
        assert status.current_quality == 100.0
        assert status.floor_status == :at_floor
        assert status.monitoring_active == true
      end
    end

    test "reports floor status correctly for different quality levels" do
      # Test at_floor
      with_mock_quality_guardian(100.0) do
        status = QualityFloor.get_floor_status()
        assert status.floor_status == :at_floor
      end

      # Test above_warning
      with_mock_quality_guardian(99.5) do
        status = QualityFloor.get_floor_status()
        assert status.floor_status == :above_warning
      end

      # Test above_critical
      with_mock_quality_guardian(97.0) do
        status = QualityFloor.get_floor_status()
        assert status.floor_status == :above_critical
      end

      # Test below_critical
      with_mock_quality_guardian(90.0) do
        status = QualityFloor.get_floor_status()
        assert status.floor_status == :below_critical
      end
    end

    test "handles quality check error in status" do
      with_mock_quality_guardian_error(:service_unavailable) do
        status = QualityFloor.get_floor_status()

        assert status.current_quality == {:error, :service_unavailable}
        assert status.floor_status == :unknown
      end
    end
  end

  # ============================================================================
  # Test Helpers and Mocking
  # ============================================================================

  defp with_mock_quality_guardian(return_score, fun) do
    original_module =
      Application.get_env(:prismatic, :quality_guardian_module, Prismatic.SEADF.QualityGuardian)

    mock_module = create_mock_quality_guardian(return_score)
    Application.put_env(:prismatic, :quality_guardian_module, mock_module)

    try do
      fun.()
    after
      Application.put_env(:prismatic, :quality_guardian_module, original_module)
    end
  end

  defp with_mock_quality_guardian(return_score) do
    fn fun -> with_mock_quality_guardian(return_score, fun) end
  end

  defp with_mock_quality_guardian_error(error, fun) do
    original_module =
      Application.get_env(:prismatic, :quality_guardian_module, Prismatic.SEADF.QualityGuardian)

    mock_module = create_mock_quality_guardian_error(error)
    Application.put_env(:prismatic, :quality_guardian_module, mock_module)

    try do
      fun.()
    after
      Application.put_env(:prismatic, :quality_guardian_module, original_module)
    end
  end

  defp with_mock_quality_guardian_error(error) do
    fn fun -> with_mock_quality_guardian_error(error, fun) end
  end

  defp with_mock_quality_history(history, fun) do
    original_module =
      Application.get_env(:prismatic, :quality_guardian_module, Prismatic.SEADF.QualityGuardian)

    mock_module = create_mock_quality_guardian_with_history(history)
    Application.put_env(:prismatic, :quality_guardian_module, mock_module)

    try do
      fun.()
    after
      Application.put_env(:prismatic, :quality_guardian_module, original_module)
    end
  end

  defp with_mock_quality_history(history) do
    fn fun -> with_mock_quality_history(history, fun) end
  end

  defp with_mock_quality_history_error(error, fun) do
    original_module =
      Application.get_env(:prismatic, :quality_guardian_module, Prismatic.SEADF.QualityGuardian)

    mock_module = create_mock_quality_guardian_history_error(error)
    Application.put_env(:prismatic, :quality_guardian_module, mock_module)

    try do
      fun.()
    after
      Application.put_env(:prismatic, :quality_guardian_module, original_module)
    end
  end

  defp with_mock_quality_history_error(error) do
    fn fun -> with_mock_quality_history_error(error, fun) end
  end

  defp with_mock_force_quality_check(return_score, fun) do
    original_module =
      Application.get_env(:prismatic, :quality_guardian_module, Prismatic.SEADF.QualityGuardian)

    mock_module = create_mock_force_quality_check(return_score)
    Application.put_env(:prismatic, :quality_guardian_module, mock_module)

    try do
      fun.()
    after
      Application.put_env(:prismatic, :quality_guardian_module, original_module)
    end
  end

  defp with_mock_force_quality_check(return_score) do
    fn fun -> with_mock_force_quality_check(return_score, fun) end
  end

  defp with_mock_force_quality_check_error(error, fun) do
    original_module =
      Application.get_env(:prismatic, :quality_guardian_module, Prismatic.SEADF.QualityGuardian)

    mock_module = create_mock_force_quality_check_error(error)
    Application.put_env(:prismatic, :quality_guardian_module, mock_module)

    try do
      fun.()
    after
      Application.put_env(:prismatic, :quality_guardian_module, original_module)
    end
  end

  defp with_mock_force_quality_check_error(error) do
    fn fun -> with_mock_force_quality_check_error(error, fun) end
  end

  defp create_mock_quality_guardian(return_score) do
    Module.create(
      MockQualityGuardian,
      quote do
        def get_current_quality_score(), do: {:ok, unquote(return_score)}
        def get_quality_history(_size), do: {:ok, [unquote(return_score)]}
        def force_quality_check(), do: {:ok, unquote(return_score)}
      end,
      Macro.Env.location(__ENV__)
    )

    MockQualityGuardian
  end

  defp create_mock_quality_guardian_error(error) do
    Module.create(
      MockQualityGuardianError,
      quote do
        def get_current_quality_score(), do: {:error, unquote(error)}
        def get_quality_history(_size), do: {:error, unquote(error)}
        def force_quality_check(), do: {:error, unquote(error)}
      end,
      Macro.Env.location(__ENV__)
    )

    MockQualityGuardianError
  end

  defp create_mock_quality_guardian_with_history(history) do
    Module.create(
      MockQualityGuardianHistory,
      quote do
        def get_current_quality_score(), do: {:ok, hd(unquote(history))}
        def get_quality_history(_size), do: {:ok, unquote(history)}
        def force_quality_check(), do: {:ok, hd(unquote(history))}
      end,
      Macro.Env.location(__ENV__)
    )

    MockQualityGuardianHistory
  end

  defp create_mock_quality_guardian_history_error(error) do
    Module.create(
      MockQualityGuardianHistError,
      quote do
        def get_current_quality_score(), do: {:ok, 100.0}
        def get_quality_history(_size), do: {:error, unquote(error)}
        def force_quality_check(), do: {:ok, 100.0}
      end,
      Macro.Env.location(__ENV__)
    )

    MockQualityGuardianHistError
  end

  defp create_mock_force_quality_check(return_score) do
    Module.create(
      MockForceQualityCheck,
      quote do
        def get_current_quality_score(), do: {:ok, unquote(return_score)}
        def get_quality_history(_size), do: {:ok, [unquote(return_score)]}
        def force_quality_check(), do: {:ok, unquote(return_score)}
      end,
      Macro.Env.location(__ENV__)
    )

    MockForceQualityCheck
  end

  defp create_mock_force_quality_check_error(error) do
    Module.create(
      MockForceQualityCheckError,
      quote do
        def get_current_quality_score(), do: {:ok, 100.0}
        def get_quality_history(_size), do: {:ok, [100.0]}
        def force_quality_check(), do: raise(unquote(error))
      end,
      Macro.Env.location(__ENV__)
    )

    MockForceQualityCheckError
  end

  defp capture_log(fun) do
    ExUnit.CaptureLog.capture_log(fun)
  end

  defp capture_telemetry_events(event_names, fun) do
    ref = make_ref()
    events = []

    handler_id = {__MODULE__, ref}
    handler_config = %{test_pid: self(), ref: ref}

    :telemetry.attach_many(
      handler_id,
      event_names,
      &telemetry_handler/4,
      handler_config
    )

    try do
      fun.()
      # Collect events
      collect_telemetry_events(ref, [])
    after
      :telemetry.detach(handler_id)
    end
  end

  defp telemetry_handler(event_name, measurements, metadata, %{test_pid: pid, ref: ref}) do
    send(pid, {:telemetry_event, ref, event_name, measurements, metadata})
  end

  defp collect_telemetry_events(ref, events, timeout \\ 100) do
    receive do
      {:telemetry_event, ^ref, event_name, measurements, metadata} ->
        event = %{
          name: event_name,
          measurements: measurements,
          metadata: metadata
        }

        collect_telemetry_events(ref, [event | events], timeout)
    after
      timeout ->
        Enum.reverse(events)
    end
  end
end

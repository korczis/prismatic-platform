defmodule PrismaticCompliance.TelemetryTest do
  @moduledoc """
  Tests for the PrismaticCompliance.Telemetry module.
  """

  use ExUnit.Case, async: true

  alias PrismaticCompliance.Telemetry

  describe "emit_framework_evaluated/4" do
    test "emits framework evaluated event with correct structure" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :framework, :evaluated],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit_framework_evaluated(:nis2, "inv-123", 150, %{
        finding_count: 10,
        evidence_count: 25,
        compliance_score: 0.72
      })

      assert_receive {:event, [:compliance, :framework, :evaluated], measurements, metadata}, 1000

      assert measurements.duration == 150
      assert measurements.finding_count == 10
      assert measurements.evidence_count == 25
      assert metadata.framework_id == :nis2
      assert metadata.target == "inv-123"
      assert metadata.compliance_score == 0.72

      :telemetry.detach(handler_id)
    end

    test "handles missing metrics gracefully" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :framework, :evaluated],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      # Call with empty metrics
      Telemetry.emit_framework_evaluated(:nis2, "inv-123", 100, %{})

      assert_receive {:event, [:compliance, :framework, :evaluated], measurements, metadata}, 1000

      assert measurements.finding_count == 0
      assert measurements.evidence_count == 0
      assert metadata.compliance_score == 0.0

      :telemetry.detach(handler_id)
    end
  end

  describe "emit_control_evaluated/4" do
    test "emits control evaluated event with correct structure" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :control, :evaluated],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit_control_evaluated("NIS2-SEC-001-C1", 25, :compliant, %{
        evidence_matched: 3,
        score: 0.95
      })

      assert_receive {:event, [:compliance, :control, :evaluated], measurements, metadata}, 1000

      assert measurements.duration == 25
      assert measurements.evidence_matched == 3
      assert metadata.control_id == "NIS2-SEC-001-C1"
      assert metadata.status == :compliant
      assert metadata.score == 0.95

      :telemetry.detach(handler_id)
    end

    test "handles all status types" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :control, :evaluated],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      statuses = [:compliant, :partial, :non_compliant, :not_assessed]

      for status <- statuses do
        Telemetry.emit_control_evaluated("CTRL-001", 10, status, %{})
        assert_receive {:event, [:compliance, :control, :evaluated], _, metadata}, 1000
        assert metadata.status == status
      end

      :telemetry.detach(handler_id)
    end
  end

  describe "emit_api_called/4" do
    test "emits api called event with correct structure" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :api, :called],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit_api_called(:evaluate_framework, 200, :ok, %{
        framework_id: :nis2,
        target: "inv-123"
      })

      assert_receive {:event, [:compliance, :api, :called], measurements, metadata}, 1000

      assert measurements.duration == 200
      assert metadata.function == :evaluate_framework
      assert metadata.result == :ok
      assert metadata.framework_id == :nis2
      assert metadata.target == "inv-123"

      :telemetry.detach(handler_id)
    end

    test "includes error result type" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :api, :called],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit_api_called(:get_control_result, 50, :error, %{
        error: "not_found"
      })

      assert_receive {:event, [:compliance, :api, :called], _, metadata}, 1000

      assert metadata.result == :error
      assert metadata.error == "not_found"

      :telemetry.detach(handler_id)
    end
  end

  describe "span/3" do
    test "wraps function and emits telemetry on success" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :api, :called],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      result = Telemetry.span(:test_operation, %{key: "value"}, fn ->
        {:ok, "success"}
      end)

      assert result == {:ok, "success"}

      assert_receive {:event, [:compliance, :api, :called], measurements, metadata}, 1000

      assert is_integer(measurements.duration)
      assert measurements.duration >= 0
      assert metadata.function == :test_operation
      assert metadata.result == :ok
      assert metadata.key == "value"

      :telemetry.detach(handler_id)
    end

    test "wraps function and emits telemetry on error tuple" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :api, :called],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      result = Telemetry.span(:failing_operation, %{}, fn ->
        {:error, :something_wrong}
      end)

      assert result == {:error, :something_wrong}

      assert_receive {:event, [:compliance, :api, :called], _, metadata}, 1000

      assert metadata.result == :error

      :telemetry.detach(handler_id)
    end

    test "wraps function and emits telemetry on exception" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :api, :called],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      assert_raise RuntimeError, "test error", fn ->
        Telemetry.span(:crashing_operation, %{}, fn ->
          raise "test error"
        end)
      end

      assert_receive {:event, [:compliance, :api, :called], _, metadata}, 1000

      assert metadata.result == :error
      assert metadata.error =~ "RuntimeError"

      :telemetry.detach(handler_id)
    end

    test "measures duration accurately" do
      test_pid = self()
      handler_id = "test-handler-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:compliance, :api, :called],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.span(:slow_operation, %{}, fn ->
        Process.sleep(50)  # 50ms delay
        :ok
      end)

      assert_receive {:event, [:compliance, :api, :called], measurements, _}, 1000

      # Should be at least 50ms
      assert measurements.duration >= 50

      :telemetry.detach(handler_id)
    end
  end

  describe "events/0" do
    test "returns all telemetry event names" do
      events = Telemetry.events()

      assert is_list(events)
      assert length(events) == 3

      assert [:compliance, :framework, :evaluated] in events
      assert [:compliance, :control, :evaluated] in events
      assert [:compliance, :api, :called] in events
    end
  end
end

defmodule Prismatic.PVM.TelemetryTest do
  @moduledoc """
  Tests for PVM advanced telemetry functionality.
  """

  use ExUnit.Case, async: true

  alias Prismatic.PVM.Telemetry

  describe "init/0" do
    test "creates ETS tables" do
      Telemetry.init()

      assert :ets.whereis(:pvm_telemetry_traces) != :undefined
      assert :ets.whereis(:pvm_telemetry_metrics) != :undefined
    end

    test "is idempotent" do
      Telemetry.init()
      Telemetry.init()
      Telemetry.init()

      assert :ets.whereis(:pvm_telemetry_traces) != :undefined
    end
  end

  describe "start_trace/1 and stop_trace/1" do
    test "starts and stops a trace successfully" do
      session_id = "test-session-#{System.unique_integer([:positive])}"

      {:ok, trace_id} = Telemetry.start_trace(session_id)
      assert String.starts_with?(trace_id, "trace-")

      {:ok, trace} = Telemetry.stop_trace(session_id)
      assert trace.status == :completed
      assert trace.completed_at != nil
      assert trace.summary.total_duration_ms >= 0
    end

    test "returns error for non-existent trace" do
      assert {:error, :not_found} = Telemetry.stop_trace("non-existent-session")
    end
  end

  describe "record_phase/5" do
    test "records phase information" do
      session_id = "phase-test-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      Telemetry.record_phase(session_id, :normalize, :ok, 10, %{task_count: 5})
      {:ok, trace} = Telemetry.get_trace(session_id)

      assert length(trace.phases) == 1
      [phase] = trace.phases
      assert phase.phase == :normalize
      assert phase.status == :ok
      assert phase.duration_ms == 10
      assert phase.metadata == %{task_count: 5}
    end

    test "records multiple phases" do
      session_id = "multi-phase-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      Telemetry.record_phase(session_id, :normalize, :ok, 10, %{})
      Telemetry.record_phase(session_id, :validate, :ok, 5, %{})
      Telemetry.record_phase(session_id, :compile, :ok, 15, %{})

      {:ok, trace} = Telemetry.get_trace(session_id)
      assert length(trace.phases) == 3
    end
  end

  describe "record_memory_snapshot/2" do
    test "records memory snapshot" do
      session_id = "memory-test-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      Telemetry.record_memory_snapshot(session_id, 1)
      Telemetry.record_memory_snapshot(session_id, 2)
      {:ok, trace} = Telemetry.get_trace(session_id)

      assert length(trace.memory_snapshots) == 2

      [snapshot1, snapshot2] = trace.memory_snapshots
      assert snapshot1.step == 1
      assert snapshot2.step == 2
      assert snapshot1.heap_size > 0
      assert snapshot1.total_memory > 0
    end
  end

  describe "record_register_access/5" do
    test "records register read access" do
      session_id = "register-test-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      Telemetry.record_register_access(session_id, 1, "r0", :read, %{data: "test"})
      {:ok, trace} = Telemetry.get_trace(session_id)

      assert length(trace.register_accesses) == 1
      [access] = trace.register_accesses
      assert access.step == 1
      assert access.register == "r0"
      assert access.operation == :read
      assert access.value_size > 0
    end

    test "records register write access" do
      session_id = "register-write-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      Telemetry.record_register_access(session_id, 1, "r0", :write, "result")
      {:ok, trace} = Telemetry.get_trace(session_id)

      [access] = trace.register_accesses
      assert access.operation == :write
    end
  end

  describe "export_trace/2" do
    test "exports trace to JSON" do
      session_id = "export-json-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      Telemetry.record_phase(session_id, :compile, :ok, 10, %{})
      {:ok, trace} = Telemetry.stop_trace(session_id)

      json = Telemetry.export_trace(trace, :json)
      assert is_binary(json)

      decoded = Jason.decode!(json)
      assert decoded["trace_id"] == trace.trace_id
      assert decoded["session_id"] == session_id
      assert decoded["status"] == "completed"
    end

    test "exports trace to map" do
      session_id = "export-map-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      {:ok, trace} = Telemetry.stop_trace(session_id)

      map = Telemetry.export_trace(trace, :map)
      assert is_map(map)
      assert map.trace_id == trace.trace_id
    end

    test "exports trace summary" do
      session_id = "export-summary-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)
      Telemetry.record_memory_snapshot(session_id, 1)
      Telemetry.record_register_access(session_id, 1, "r0", :write, "test")
      {:ok, trace} = Telemetry.stop_trace(session_id)

      summary = Telemetry.export_trace(trace, :summary)
      assert summary.trace_id == trace.trace_id
      assert summary.status == :completed
      assert summary.step_count >= 0
    end
  end

  describe "record_pipeline_metrics/2 and get_pipeline_metrics/1" do
    test "records and retrieves pipeline metrics" do
      session_id = "pipeline-metrics-#{System.unique_integer([:positive])}"

      metrics = %{
        normalize_duration_ms: 5,
        validate_duration_ms: 3,
        compile_duration_ms: 10,
        execute_duration_ms: 100,
        step_count: 5,
        instruction_count: 5
      }

      Telemetry.record_pipeline_metrics(session_id, metrics)
      {:ok, retrieved} = Telemetry.get_pipeline_metrics(session_id)

      assert retrieved.session_id == session_id
      assert retrieved.normalize_duration_ms == 5
      assert retrieved.validate_duration_ms == 3
      assert retrieved.compile_duration_ms == 10
      assert retrieved.execute_duration_ms == 100
      assert retrieved.total_duration_ms == 118
      assert retrieved.step_count == 5
      assert retrieved.status == :ok
    end

    test "returns error for non-existent metrics" do
      assert {:error, :not_found} = Telemetry.get_pipeline_metrics("non-existent")
    end
  end

  describe "list_pipeline_metrics/0" do
    test "lists all pipeline metrics" do
      session_id1 = "list-metrics-1-#{System.unique_integer([:positive])}"
      session_id2 = "list-metrics-2-#{System.unique_integer([:positive])}"

      Telemetry.record_pipeline_metrics(session_id1, %{step_count: 5})
      Telemetry.record_pipeline_metrics(session_id2, %{step_count: 10})

      metrics = Telemetry.list_pipeline_metrics()
      assert is_list(metrics)

      session_ids = Enum.map(metrics, & &1.session_id)
      assert session_id1 in session_ids
      assert session_id2 in session_ids
    end
  end

  describe "trace summary calculation" do
    test "calculates memory peak correctly" do
      session_id = "summary-memory-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)

      # Record snapshots (memory will vary but we can verify structure)
      Telemetry.record_memory_snapshot(session_id, 1)
      Telemetry.record_memory_snapshot(session_id, 2)
      Telemetry.record_memory_snapshot(session_id, 3)

      {:ok, trace} = Telemetry.stop_trace(session_id)

      assert trace.summary.memory_peak_bytes > 0
      assert trace.summary.memory_avg_bytes > 0
      assert trace.summary.step_count == 3
    end

    test "counts register reads and writes correctly" do
      session_id = "summary-registers-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)

      Telemetry.record_register_access(session_id, 1, "r0", :read, "value1")
      Telemetry.record_register_access(session_id, 2, "r0", :write, "value2")
      Telemetry.record_register_access(session_id, 3, "r1", :read, "value3")
      Telemetry.record_register_access(session_id, 4, "r1", :write, "value4")
      Telemetry.record_register_access(session_id, 5, "r2", :read, "value5")

      {:ok, trace} = Telemetry.stop_trace(session_id)

      assert trace.summary.register_reads == 3
      assert trace.summary.register_writes == 2
    end

    test "counts error phases correctly" do
      session_id = "summary-errors-#{System.unique_integer([:positive])}"

      {:ok, _} = Telemetry.start_trace(session_id)

      Telemetry.record_phase(session_id, :normalize, :ok, 10, %{})
      Telemetry.record_phase(session_id, :validate, :error, 5, %{})
      Telemetry.record_phase(session_id, :compile, :ok, 15, %{})

      {:ok, trace} = Telemetry.stop_trace(session_id)

      assert trace.summary.error_count == 1
    end
  end
end

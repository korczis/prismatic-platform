defmodule Prismatic.VisitorIntelligence.TelemetryTest do
  @moduledoc """
  Test suite for visitor intelligence telemetry emission.

  Tests all telemetry events in the standardized HAWKEYE telemetry specification:
  - Ingest events: received, enqueued, disabled, error
  - Pipeline events: stage start/stop/error
  - Rate limit events: allowed, blocked
  - Safety events: fallback, malformed

  ## Test Strategy

  Uses :telemetry.attach/4 to capture emitted events and verify:
  1. Event names are correct
  2. Measurements contain required fields
  3. Metadata contains required fields
  4. No exceptions are raised during emission
  5. Safe execution pattern works correctly
  """

  use ExUnit.Case, async: true

  alias Prismatic.VisitorIntelligence.Telemetry

  require Logger

  @moduletag capture_log: true

  # Test helper to capture telemetry events
  defp capture_telemetry_events(event_patterns, fun) do
    ref = make_ref()
    handler_id = "test_handler_#{System.unique_integer()}"

    :telemetry.attach_many(
      handler_id,
      event_patterns,
      fn event_name, measurements, metadata, _config ->
        send(self(), {ref, event_name, measurements, metadata})
      end,
      nil
    )

    try do
      fun.()

      # Collect all events that were emitted
      events = collect_events(ref, [])
      events

    after
      :telemetry.detach(handler_id)
    end
  end

  defp collect_events(ref, acc) do
    receive do
      {^ref, event_name, measurements, metadata} ->
        collect_events(ref, [{event_name, measurements, metadata} | acc])
    after
      100 -> Enum.reverse(acc)
    end
  end

  describe "ingest telemetry" do
    test "emit_ingest_received/3 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :ingest, :received]], fn ->
        Telemetry.emit_ingest_received("test_workspace", "page_view", %{payload_size: 1024})
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :ingest, :received]
      assert measurements == %{count: 1}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:event_type] == "page_view"
      assert metadata[:payload_size] == 1024
    end

    test "emit_ingest_enqueued/3 emits correct event with duration" do
      events = capture_telemetry_events([[:prismatic, :vi, :ingest, :enqueued]], fn ->
        Telemetry.emit_ingest_enqueued("test_workspace", "click", 45)
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :ingest, :enqueued]
      assert measurements == %{count: 1, duration_ms: 45}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:event_type] == "click"
    end

    test "emit_ingest_enqueued/2 emits correct event without duration" do
      events = capture_telemetry_events([[:prismatic, :vi, :ingest, :enqueued]], fn ->
        Telemetry.emit_ingest_enqueued("test_workspace", "form_submit")
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :ingest, :enqueued]
      assert measurements == %{count: 1}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:event_type] == "form_submit"
    end

    test "emit_ingest_disabled/2 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :ingest, :disabled]], fn ->
        Telemetry.emit_ingest_disabled("test_workspace", "page_view")
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :ingest, :disabled]
      assert measurements == %{count: 1}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:event_type] == "page_view"
    end

    test "emit_ingest_error/4 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :ingest, :error]], fn ->
        Telemetry.emit_ingest_error("test_workspace", "page_view", "invalid_payload", 123)
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :ingest, :error]
      assert measurements == %{count: 1, duration_ms: 123}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:event_type] == "page_view"
      assert metadata[:error_reason] == "invalid_payload"
    end
  end

  describe "pipeline telemetry" do
    test "emit_stage_start/3 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :pipeline, :stage, :start]], fn ->
        Telemetry.emit_stage_start("test_workspace", "validation", "msg_123")
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :pipeline, :stage, :start]
      assert measurements == %{count: 1}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:stage_name] == "validation"
      assert metadata[:message_id] == "msg_123"
    end

    test "emit_stage_stop/4 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :pipeline, :stage, :stop]], fn ->
        Telemetry.emit_stage_stop("test_workspace", "enrichment", "msg_456", 234)
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :pipeline, :stage, :stop]
      assert measurements == %{count: 1, stage_duration_ms: 234}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:stage_name] == "enrichment"
      assert metadata[:message_id] == "msg_456"
    end

    test "emit_stage_error/5 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :pipeline, :stage, :error]], fn ->
        Telemetry.emit_stage_error("test_workspace", "scoring", "msg_789", "timeout", 567)
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :pipeline, :stage, :error]
      assert measurements == %{count: 1, stage_duration_ms: 567}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:stage_name] == "scoring"
      assert metadata[:message_id] == "msg_789"
      assert metadata[:failure_reason] == "timeout"
    end
  end

  describe "rate limit telemetry" do
    test "emit_rate_limit_allowed/3 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :rate_limit, :allowed]], fn ->
        Telemetry.emit_rate_limit_allowed("192.168.1.100", "test_workspace", "/api/beacon")
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :rate_limit, :allowed]
      assert measurements == %{count: 1}
      assert metadata[:ip] == "192.168.1.100"
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:endpoint] == "/api/beacon"
    end

    test "emit_rate_limit_blocked/5 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :rate_limit, :blocked]], fn ->
        Telemetry.emit_rate_limit_blocked("192.168.1.200", "test_workspace", "/api/beacon", :ip, 45)
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :rate_limit, :blocked]
      assert measurements == %{count: 1}
      assert metadata[:ip] == "192.168.1.200"
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:endpoint] == "/api/beacon"
      assert metadata[:limit_type] == :ip
      assert metadata[:retry_after] == 45
    end
  end

  describe "safety telemetry" do
    test "emit_safety_fallback/3 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :safety, :fallback]], fn ->
        Telemetry.emit_safety_fallback("unknown", "default_workspace", "feature_flag_error")
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :safety, :fallback]
      assert measurements == %{count: 1}
      assert metadata[:workspace_id] == "unknown"
      assert metadata[:fallback_type] == "default_workspace"
      assert metadata[:reason] == "feature_flag_error"
    end

    test "emit_safety_malformed/3 emits correct event" do
      events = capture_telemetry_events([[:prismatic, :vi, :safety, :malformed]], fn ->
        Telemetry.emit_safety_malformed("test_workspace", "json_payload", "missing_session_id")
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :safety, :malformed]
      assert measurements == %{count: 1}
      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:payload_type] == "json_payload"
      assert metadata[:validation_error] == "missing_session_id"
    end

    test "emit_safety_malformed/3 handles nil workspace_id" do
      events = capture_telemetry_events([[:prismatic, :vi, :safety, :malformed]], fn ->
        Telemetry.emit_safety_malformed(nil, "raw_data", "unparseable")
      end)

      assert [event] = events
      {event_name, measurements, metadata} = event

      assert event_name == [:prismatic, :vi, :safety, :malformed]
      assert measurements == %{count: 1}
      assert metadata[:workspace_id] == nil
      assert metadata[:payload_type] == "raw_data"
      assert metadata[:validation_error] == "unparseable"
    end
  end

  describe "safe execution" do
    test "telemetry never crashes even if :telemetry.execute/3 fails" do
      # This test verifies that our safe_execute wrapper works
      # We can't easily mock :telemetry.execute/3 so we test by calling
      # our functions and ensuring they don't crash

      try do
        # These should not raise exceptions
        assert :ok == Telemetry.emit_ingest_received("test", "page_view")
        assert :ok == Telemetry.emit_stage_start("test", "validation", "msg_1")
        assert :ok == Telemetry.emit_rate_limit_allowed("1.1.1.1", "test", "/api")
        assert :ok == Telemetry.emit_safety_fallback("test", "fallback", "reason")
      rescue
        _ ->
          flunk("Telemetry functions should never raise exceptions")
      end
    end

    test "all telemetry functions return :ok" do
      # Every telemetry function should return :ok regardless of success/failure
      assert :ok == Telemetry.emit_ingest_received("test", "page_view")
      assert :ok == Telemetry.emit_ingest_enqueued("test", "page_view", 100)
      assert :ok == Telemetry.emit_ingest_disabled("test", "page_view")
      assert :ok == Telemetry.emit_ingest_error("test", "page_view", "error", 50)

      assert :ok == Telemetry.emit_stage_start("test", "validation", "msg_1")
      assert :ok == Telemetry.emit_stage_stop("test", "validation", "msg_1", 200)
      assert :ok == Telemetry.emit_stage_error("test", "validation", "msg_1", "timeout", 150)

      assert :ok == Telemetry.emit_rate_limit_allowed("1.1.1.1", "test", "/api")
      assert :ok == Telemetry.emit_rate_limit_blocked("1.1.1.1", "test", "/api", :ip, 60)

      assert :ok == Telemetry.emit_safety_fallback("test", "fallback", "reason")
      assert :ok == Telemetry.emit_safety_malformed("test", "payload", "error")
    end
  end

  describe "parameter validation" do
    test "handles invalid parameters gracefully" do
      # Test with nil values - should not crash
      assert :ok == Telemetry.emit_ingest_received(nil, nil)
      assert :ok == Telemetry.emit_stage_start(nil, nil, nil)
      assert :ok == Telemetry.emit_rate_limit_allowed(nil, nil, nil)

      # Test with invalid types - should not crash
      assert :ok == Telemetry.emit_ingest_received(123, %{})
      assert :ok == Telemetry.emit_stage_error([], :atom, {}, "error", "not_number")
    end

    test "metadata maps are merged correctly" do
      events = capture_telemetry_events([[:prismatic, :vi, :ingest, :received]], fn ->
        Telemetry.emit_ingest_received("test_workspace", "page_view", %{
          payload_size: 2048,
          custom_field: "custom_value"
        })
      end)

      assert [event] = events
      {_, _, metadata} = event

      assert metadata[:workspace_id] == "test_workspace"
      assert metadata[:event_type] == "page_view"
      assert metadata[:payload_size] == 2048
      assert metadata[:custom_field] == "custom_value"
    end
  end
end
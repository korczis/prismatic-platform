defmodule Prismatic.Observability.EventNormalizerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Observability.EventNormalizer
  alias Prismatic.Observability.LogEvent

  test "normalize/4 produces a LogEvent with expected fields" do
    event =
      EventNormalizer.normalize(:warning, "low fuel", t(),
        request_id: "abc",
        subsystem: :ignition,
        module: SomeMod
      )

    assert %LogEvent{} = event
    assert event.level == :warning
    assert event.message == "low fuel"
    assert event.request_id == "abc"
    assert event.subsystem == "ignition"
    assert event.module == "SomeMod"
    assert is_binary(event.fingerprint)
    assert event.severity_score >= 50
    assert event.timestamp != nil
  end

  test "redacts secrets in metadata" do
    event = EventNormalizer.normalize(:info, "x", t(), api_key: "shouldhide", normal: "ok")
    refute event.metadata["api_key"] == "shouldhide"
    assert event.metadata["api_key"] == "[REDACTED]"
    assert event.metadata["normal"] == "ok"
  end

  test "errors are flagged as autoheal candidates" do
    event = EventNormalizer.normalize(:error, "boom", t(), [])
    assert event.autoheal_candidate == true
  end

  test "info events with no special markers are not autoheal candidates" do
    event = EventNormalizer.normalize(:info, "ok", t(), [])
    refute event.autoheal_candidate
  end

  test "events with crash_reason metadata become :crash kind" do
    event = EventNormalizer.normalize(:error, "boom", t(), crash_reason: {:throw, :reason})
    assert event.kind == "crash"
    assert event.autoheal_candidate
  end

  defp t, do: {{2026, 5, 7}, {1, 42, 13, 482}}
end

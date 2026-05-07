defmodule Prismatic.Observability.FormatterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Observability.Formatter

  describe "format/4 — common contract" do
    test "always emits ISO8601 UTC with millisecond precision" do
      out = format(:info, "ok", {{2026, 5, 7}, {1, 42, 13, 482}}, [])
      assert out =~ ~r/2026-05-07T01:42:13\.482Z/
    end

    test "trailing newline" do
      assert format(:info, "x", {{2026, 5, 7}, {0, 0, 0, 0}}, []) |> String.ends_with?("\n")
    end

    test "never raises on bad input" do
      output = Formatter.format(:info, "x", :bogus_timestamp, [])
      assert IO.iodata_to_binary(output) =~ "x"
    end
  end

  describe "format/4 — pretty mode (dev/test)" do
    setup do
      Application.put_env(:prismatic, :observability_format, :pretty)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_format) end)
      :ok
    end

    test "level label appears" do
      assert format(:warning, "danger", t(), []) =~ "WARN"
      assert format(:error, "boom", t(), []) =~ "ERROR"
    end

    test "subsystem appears in brackets" do
      assert format(:info, "x", t(), subsystem: :osint) =~ "osint"
    end

    test "request_id is rendered shortened" do
      out = format(:info, "x", t(), request_id: "Fs1WAbcdEfgh1234")
      assert out =~ "req=Fs1WAbcd…"
    end

    test "duration_ms is rendered" do
      assert format(:info, "x", t(), duration_ms: 42) =~ "dur=42ms"
    end

    test "newlines are collapsed for grep-friendliness" do
      assert format(:info, "line1\nline2", t(), []) =~ "line1 ⏎ line2"
    end
  end

  describe "format/4 — JSON mode (prod)" do
    setup do
      Application.put_env(:prismatic, :observability_format, :json)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_format) end)
      :ok
    end

    test "single-line JSON object" do
      raw = format(:info, "hello", t(), request_id: "abc", user_id: 42)
      [line | _] = String.split(raw, "\n", trim: true)
      assert {:ok, decoded} = Jason.decode(line)
      assert decoded["msg"] == "hello"
      assert decoded["level"] == "info"
      assert decoded["request_id"] == "abc"
      assert decoded["user_id"] == 42
      assert decoded["@timestamp"] =~ ~r/^\d{4}-\d{2}-\d{2}T/
    end

    test "redacts canonical secret keys" do
      out = format(:info, "x", t(), password: "supersecret", api_key: "abc123")
      assert out =~ "[REDACTED]"
      refute out =~ "supersecret"
      refute out =~ "abc123"
    end

    test "encodes mfa tuple readably" do
      out = format(:info, "x", t(), some_mfa: {Foo.Bar, :baz, 2})
      assert out =~ "Foo.Bar.baz/2"
    end
  end

  defp format(level, msg, ts, meta),
    do: IO.iodata_to_binary(Formatter.format(level, msg, ts, meta))

  defp t, do: {{2026, 5, 7}, {1, 42, 13, 482}}
end

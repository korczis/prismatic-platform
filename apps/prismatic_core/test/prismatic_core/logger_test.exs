defmodule Prismatic.LoggerTest do
  # NOTE: This module is intentionally NOT async because several tests
  # toggle global Application env (observability_format, observability_density)
  # and parallel execution would cause flakiness across test files.
  use ExUnit.Case, async: false

  alias Prismatic.Logger, as: PL

  doctest Prismatic.Logger

  # ------------------------------------------------------------------
  # Original happy-path tests (preserved verbatim from the pre-hardening
  # baseline so we prove backward compatibility).
  # ------------------------------------------------------------------

  describe "format/4 — baseline" do
    test "produces non-empty iodata for a basic info log line" do
      ts = {{2026, 5, 8}, {12, 34, 56, 789}}
      out = PL.format(:info, "hello world", ts, [])
      assert IO.iodata_length(out) > 0
      str = IO.iodata_to_binary(out)
      assert str =~ "hello world"
      assert str =~ "2026-05-08T12:34:56.789Z"
    end

    test "redacts known secret keys in metadata (JSON mode)" do
      ts = {{2026, 5, 8}, {12, 0, 0, 0}}

      Application.put_env(:prismatic, :observability_format, :json)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_format) end)

      out = PL.format(:info, "leak test", ts, api_key: "ABC", user_id: "u1")
      str = IO.iodata_to_binary(out)
      assert str =~ "[REDACTED]"
      refute str =~ "ABC"
      assert str =~ "u1"
    end

    test "never crashes on weird metadata — refs and pids encode safely" do
      ts = {{2026, 5, 8}, {12, 0, 0, 0}}
      out = PL.format(:warning, "weird meta", ts, ref: make_ref(), pid: self())
      assert IO.iodata_length(out) > 0
    end
  end

  describe "metadata_keys/0 and redacted_keys/0" do
    test "metadata_keys returns the canonical list including MFA fields" do
      keys = PL.metadata_keys()
      assert is_list(keys)
      assert :request_id in keys
      assert :trace_id in keys
      assert :user_id in keys
      assert :module in keys
      assert :function in keys
      assert :line in keys
      assert :file in keys
    end

    test "redact?/1 detects known secret atoms and rejects unknowns" do
      assert PL.redact?(:password)
      assert PL.redact?(:api_key)
      refute PL.redact?(:request_id)
      refute PL.redact?(:not_a_key)
    end
  end

  # ------------------------------------------------------------------
  # FORMATTER CRASH regression tests (Phase 1).
  #
  # These reproduce the original failure: messages handed to the
  # formatter as `{:string, content}` tuples (OTP 26+ shape from
  # certain Logger pipeline paths) would crash `IO.chardata_to_string/1`,
  # which the rescue clause then tried to call again, producing the
  # opaque "FORMATTER CRASH: {string,...}" terminal output.
  #
  # After Phase 1, ALL of these MUST produce readable iodata WITHOUT
  # raising and WITHOUT emitting "FORMATTER CRASH".
  # ------------------------------------------------------------------

  describe "format/4 — malformed message regression (Phase 1)" do
    @ts {{2026, 5, 8}, {15, 59, 34, 781}}

    test "{:string, binary} tuple is unwrapped — original FORMATTER CRASH shape" do
      msg = {:string, "Unexpected discovery response during embeddings initialization: [], using simple routing"}
      out = PL.format(:warning, msg, @ts, [])
      str = IO.iodata_to_binary(out)
      refute str =~ "FORMATTER CRASH"
      refute str =~ "FORMATTER_FALLBACK"
      assert str =~ "Unexpected discovery response"
      assert str =~ "embeddings initialization"
    end

    test "{:string, iolist} is unwrapped" do
      msg = {:string, ["hello ", ?w, ?o, ?r, ?l, ?d]}
      out = PL.format(:info, msg, @ts, [])
      assert IO.iodata_to_binary(out) =~ "hello world"
    end

    test "{:report, map} produces bounded inspect output" do
      msg = {:report, %{event: :supervisor_terminated, reason: :shutdown, child: :worker}}
      out = PL.format(:warning, msg, @ts, [])
      str = IO.iodata_to_binary(out)
      refute str =~ "FORMATTER_FALLBACK"
      assert str =~ "supervisor_terminated"
    end

    test "{:report, keyword} produces bounded inspect output" do
      msg = {:report, [event: :gc, count: 42]}
      out = PL.format(:debug, msg, @ts, [])
      str = IO.iodata_to_binary(out)
      refute str =~ "FORMATTER_FALLBACK"
      assert str =~ "event"
    end

    test "atom message is coerced to inspect form (does not crash)" do
      out = PL.format(:info, :hello_atom, @ts, [])
      str = IO.iodata_to_binary(out)
      refute str =~ "FORMATTER_FALLBACK"
      assert str =~ ":hello_atom"
    end

    test "raw struct message is coerced to inspect form" do
      out = PL.format(:info, %URI{scheme: "https", host: "example.com"}, @ts, [])
      str = IO.iodata_to_binary(out)
      refute str =~ "FORMATTER_FALLBACK"
      assert str =~ "URI"
    end

    test "very long binary message is truncated by safe_truncate (JSON mode)" do
      Application.put_env(:prismatic, :observability_format, :json)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_format) end)

      huge = String.duplicate("x", 20_000)
      out = PL.format(:info, huge, @ts, [])
      str = IO.iodata_to_binary(out)
      # JSON msg field is bounded to 8 KB
      assert byte_size(str) < 12_000
      assert str =~ "\"msg\":"
    end

    test "metadata containing nested collection is bounded by per-collection cap (JSON mode)" do
      Application.put_env(:prismatic, :observability_format, :json)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_format) end)

      # 200-element nested list × ~100 bytes/element = 20k+ unbounded.
      # With @max_collection_size=100, head is encoded + "__truncated__"
      # marker; tail is dropped. Result should be <50% of the unbounded
      # size and contain the truncation marker.
      huge_metadata_value = List.duplicate(%{a: String.duplicate("y", 100)}, 200)
      out = PL.format(:warning, "bounded check", @ts, custom: huge_metadata_value)
      str = IO.iodata_to_binary(out)

      # Without the per-collection cap, this would be ~21k. The cap
      # roughly halves it (~11k). Threshold gives some margin for JSON
      # framing overhead while still proving bounding.
      assert byte_size(str) < 16_000
      assert str =~ "bounded check"
      assert str =~ "truncated 100 more"
    end
  end

  # ------------------------------------------------------------------
  # MFA prominence tests (Phase 2).
  # ------------------------------------------------------------------

  describe "format/4 — MFA visibility (Phase 2)" do
    @ts {{2026, 5, 8}, {15, 59, 34, 781}}

    test "pretty :normal density displays last-two module components + line" do
      meta = [
        module: Prismatic.MCP.ParentWatchdog,
        function: "start/0",
        line: 61,
        file: "lib/prismatic/mcp/parent_watchdog.ex"
      ]

      out = PL.format(:info, "watching parent", @ts, meta)
      str = IO.iodata_to_binary(out)
      assert str =~ "MCP.ParentWatchdog.start/0"
      assert str =~ ":61"
      # full module path NOT shown in normal density
      refute str =~ "Prismatic.MCP.ParentWatchdog.start/0"
    end

    test "pretty :verbose density displays full module + source file + line" do
      Application.put_env(:prismatic, :observability_density, :verbose)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_density) end)

      meta = [
        module: Prismatic.MCP.ParentWatchdog,
        function: "start/0",
        line: 61,
        file: "lib/prismatic/mcp/parent_watchdog.ex"
      ]

      out = PL.format(:info, "watching parent", @ts, meta)
      str = IO.iodata_to_binary(out)
      assert str =~ "Prismatic.MCP.ParentWatchdog.start/0"
      assert str =~ "lib/prismatic/mcp/parent_watchdog.ex"
      assert str =~ ":61"
    end

    test "pretty :compact density drops timestamp ms, brackets, line" do
      Application.put_env(:prismatic, :observability_density, :compact)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_density) end)

      meta = [
        module: Prismatic.MCP.ParentWatchdog,
        function: "start/0",
        line: 61,
        subsystem: :"prismatic.mcp"
      ]

      out = PL.format(:info, "watching", @ts, meta)
      str = IO.iodata_to_binary(out)
      # second-precision timestamp (no .781)
      assert str =~ "2026-05-08T15:59:34Z"
      refute str =~ "2026-05-08T15:59:34.781Z"
      # MFA without :line
      assert str =~ "MCP.ParentWatchdog.start/0"
      refute str =~ ":61"
      # no subsystem brackets
      refute str =~ "[prismatic.mcp]"
    end

    test "JSON mode emits structured module/function/arity/mfa fields" do
      Application.put_env(:prismatic, :observability_format, :json)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_format) end)

      meta = [
        module: Prismatic.MCP.ParentWatchdog,
        function: "start/0",
        line: 61,
        file: "lib/prismatic/mcp/parent_watchdog.ex"
      ]

      out = PL.format(:info, "watching parent", @ts, meta)
      str = IO.iodata_to_binary(out)
      {:ok, decoded} = Jason.decode(String.trim(str))
      assert decoded["module"] == "Prismatic.MCP.ParentWatchdog"
      assert decoded["function"] == "start"
      assert decoded["arity"] == 0
      assert decoded["mfa"] == "Prismatic.MCP.ParentWatchdog.start/0"
      assert decoded["line"] == 61
      assert decoded["file"] == "lib/prismatic/mcp/parent_watchdog.ex"
    end

    test "missing MFA metadata produces no MFA field — no spurious values" do
      out = PL.format(:info, "no mfa", @ts, [])
      str = IO.iodata_to_binary(out)
      refute str =~ ".start/"
      refute str =~ "Prismatic.MCP"
    end
  end

  # ------------------------------------------------------------------
  # safe_inspect/2 (Phase 3).
  # ------------------------------------------------------------------

  describe "safe_inspect/2 (Phase 3)" do
    test "returns bounded string for arbitrary term" do
      assert PL.safe_inspect([1, 2, 3]) == "[1, 2, 3]"
      assert PL.safe_inspect(:atom) == ":atom"
      assert PL.safe_inspect("string") == "\"string\""
    end

    test "respects custom limit option" do
      list = Enum.to_list(1..1000)
      result = PL.safe_inspect(list, limit: 5)
      # truncated by inspect's :limit
      assert result =~ "..."
      assert String.length(result) < 100
    end

    test "respects printable_limit on large binaries" do
      huge = String.duplicate("x", 5_000)
      result = PL.safe_inspect(huge, printable_limit: 64)
      assert String.length(result) < 200
    end
  end

  # ------------------------------------------------------------------
  # density/0 introspection (Phase 2).
  # ------------------------------------------------------------------

  describe "density/0 and mode/0" do
    test "density/0 defaults to :normal" do
      Application.delete_env(:prismatic, :observability_density)
      assert PL.density() == :normal
    end

    test "density/0 honors valid override" do
      Application.put_env(:prismatic, :observability_density, :compact)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_density) end)
      assert PL.density() == :compact
    end

    test "density/0 falls back to :normal on invalid value" do
      Application.put_env(:prismatic, :observability_density, :weird)
      on_exit(fn -> Application.delete_env(:prismatic, :observability_density) end)
      assert PL.density() == :normal
    end
  end
end

defmodule Prismatic.Observability.BootstrapTest do
  @moduledoc """
  Regression: bootstrap diagnostics emitted

      :error [bootstrap] osint_sources_load: loaded 0 — expected ~27332 (loaded 0)

  on every dev startup whenever the OSINT 27k knowledge base wasn't fully
  checked out. The level/threshold logic is correct for production but the
  expected count was hardcoded at 27_332 and not tunable per-environment,
  so dev checkouts polluted logs with spurious `:error` lines.

  The fix made `expected_sources` configurable. These tests pin the
  classification contract `phase_report/4` -> `classify_count/3` relies on:

    * `expected == 0` (or unset)              → :info  regardless of count
    * `count == 0 and expected > 0`           → :error (degraded load)
    * `count < expected * 0.9 and expected>0` → :warning
    * `count >= expected * 0.9`               → :info

  Tests exercise `phase_report/4` end-to-end via `:telemetry` rather than
  reaching into the private `classify_count/3` so the contract observed by
  monitoring is what's actually pinned.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Observability.Bootstrap

  describe "phase_report/4 — classification level vs count/expected" do
    setup do
      ref = make_ref()
      handler_id = {__MODULE__, ref}

      :telemetry.attach(
        handler_id,
        [:prismatic, :observability, :bootstrap, :report],
        fn _event, measurements, metadata, %{pid: pid, ref: ref} ->
          send(pid, {:bootstrap_report, ref, measurements, metadata})
        end,
        %{pid: self(), ref: ref}
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      {:ok, ref: ref}
    end

    test "expected: 0 yields :info for count == 0 (dev/test environments without baseline)",
         %{ref: ref} do
      :ok =
        Bootstrap.phase_report(
          :osint_sources_load,
          {:ok, %{count: 0, indexed: 0, failed: 0}},
          42,
          expected: 0
        )

      assert_receive {:bootstrap_report, ^ref, _measurements, %{level: :info}}
    end

    test "count == 0 and expected > 0 yields :error (true degraded production load)",
         %{ref: ref} do
      :ok =
        Bootstrap.phase_report(
          :osint_sources_load,
          {:ok, %{count: 0, indexed: 0, failed: 0}},
          42,
          expected: 27_332
        )

      assert_receive {:bootstrap_report, ^ref, _measurements, %{level: :error}}
    end

    test "count below 90% of expected yields :warning (partial load)", %{ref: ref} do
      :ok =
        Bootstrap.phase_report(
          :osint_sources_load,
          {:ok, %{count: 1_000, indexed: 1_000, failed: 0}},
          42,
          expected: 27_332
        )

      assert_receive {:bootstrap_report, ^ref, _measurements, %{level: :warning}}
    end

    test "count at or above 90% of expected yields :info (healthy)", %{ref: ref} do
      :ok =
        Bootstrap.phase_report(
          :osint_sources_load,
          {:ok, %{count: 27_332, indexed: 27_332, failed: 0}},
          42,
          expected: 27_332
        )

      assert_receive {:bootstrap_report, ^ref, _measurements, %{level: :info}}
    end

    test "missing :expected metadata defaults to 0 → :info even when count is 0",
         %{ref: ref} do
      # phase_report/4 with no `:expected` keyword should not generate
      # spurious :error logs — the absence of an expectation is not a
      # degraded state.
      :ok =
        Bootstrap.phase_report(
          :osint_sources_load,
          {:ok, %{count: 0, indexed: 0, failed: 0}},
          42,
          []
        )

      assert_receive {:bootstrap_report, ^ref, _measurements, %{level: :info}}
    end

    test "{:error, reason} result classifies as :error regardless of expected", %{ref: ref} do
      :ok =
        Bootstrap.phase_report(
          :osint_sources_load,
          {:error, :sources_directory_missing},
          0,
          expected: 0
        )

      assert_receive {:bootstrap_report, ^ref, _measurements, %{level: :error}}
    end
  end

  describe "rate_per_second/2 — division-by-zero guard" do
    test "duration_ms == 0 does not raise, returns finite float" do
      # Empty-directory bootstrap completes in sub-millisecond time and
      # `duration_ms` rounds to 0. Without flooring the divisor this raised
      # ArithmeticError and crashed the async load Task silently.
      assert Bootstrap.rate_per_second(0, 0) == 0.0
      assert Bootstrap.rate_per_second(100, 0) == 100_000.0
    end

    test "negative duration_ms returns 0.0 (defensive against monotonic clock skew)" do
      assert Bootstrap.rate_per_second(100, -1) == 0.0
    end
  end
end

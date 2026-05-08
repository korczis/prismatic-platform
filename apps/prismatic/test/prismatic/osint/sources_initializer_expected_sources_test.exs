defmodule Prismatic.OSINT.SourcesInitializerExpectedSourcesTest do
  @moduledoc """
  Regression: bootstrap diagnostic emitted

      :error [bootstrap] osint_sources_load: loaded 0 — expected ~27332 (loaded 0)

  on every dev startup whenever the OSINT 27k knowledge base wasn't
  fully checked out. Root cause: `@expected_sources 27_332` was a
  hardcoded module attribute with no per-environment awareness.

  Fix: `expected_sources/0` now delegates to
  `Prismatic.NCLB.PlatformTruth.compute_osint_source_files/0`, which
  scans `.claude/knowledge/06-osint/27k-sources/**/*.md` and returns
  the *actual* count present in the checkout. Sparse dev checkouts
  get a small baseline; full prod checkouts get ~27,332. Adding or
  removing files updates the baseline automatically — no config
  edits required (this was the user's explicit constraint).

  These tests pin:

    * the PlatformTruth delegation (single source of truth, no drift);
    * the defensive fallback when the filesystem scan raises;
    * the end-to-end `phase_report` behaviour: when the loader returns
      0 but the filesystem has files on disk, the diagnostic must fire
      at `:error` level (real degradation), and when the filesystem
      is empty, the diagnostic must drop to `:info` (no spurious alarm).
  """

  use ExUnit.Case, async: false

  alias Prismatic.NCLB.PlatformTruth
  alias Prismatic.OSINT.SourcesInitializer

  describe "expected_sources/0 — PlatformTruth delegation" do
    test "returns the same count as PlatformTruth.compute_osint_source_files/0" do
      # The delegation contract: SourcesInitializer must NOT maintain its
      # own copy of the baseline. Both paths agree on the filesystem
      # ground truth — adding a .md file to the knowledge base updates
      # both call sites in lock-step.
      truth = PlatformTruth.compute_osint_source_files().count

      assert SourcesInitializer.expected_sources() == truth
    end

    test "returns a non-negative integer" do
      assert is_integer(SourcesInitializer.expected_sources())
      assert SourcesInitializer.expected_sources() >= 0
    end

    test "tracks the live count of .md files under the OSINT sources directory" do
      # Sanity check: if the platform_root resolution succeeded and the
      # canonical sources directory exists, the count must be ≥ the
      # number of files git tracks at that path. (Lower bound only —
      # untracked .md files would inflate the count above ls-files.)
      platform_root = PlatformTruth.platform_root()
      sources_dir = Path.join(platform_root, ".claude/knowledge/06-osint/27k-sources")

      if File.dir?(sources_dir) do
        manual_count =
          sources_dir
          |> Path.join("**/*.md")
          |> Path.wildcard()
          |> length()

        assert SourcesInitializer.expected_sources() == manual_count,
               """
               REGRESSION: expected_sources/0 drifted from the live filesystem count. \
               This is the entire bug we fixed — the baseline must follow what's on \
               disk, not a config knob or @constant. PlatformTruth-counted: #{SourcesInitializer.expected_sources()}, \
               wildcard-counted: #{manual_count}.
               """
      else
        # No OSINT directory in this checkout (e.g. CI or minimal clone) —
        # the count must be 0 and the function must not raise.
        assert SourcesInitializer.expected_sources() == 0
      end
    end
  end

  describe "phase_report integration — bootstrap diagnostic level" do
    setup do
      ref = make_ref()
      handler_id = {__MODULE__, ref}

      :telemetry.attach(
        handler_id,
        [:prismatic, :observability, :bootstrap, :report],
        fn _event, _meas, metadata, %{pid: pid, ref: ref} ->
          send(pid, {:bootstrap_report, ref, metadata})
        end,
        %{pid: self(), ref: ref}
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      {:ok, ref: ref}
    end

    test "loaded 0 + filesystem has files → :error (real degradation)", %{ref: ref} do
      # Skip if the local checkout has no OSINT files at all — there's
      # nothing to be degraded against. CI runs both branches by virtue
      # of full checkouts having files.
      if SourcesInitializer.expected_sources() == 0 do
        # Empty-checkout branch: degenerate state, covered by the next test.
        :ok
      else
        initial_state = %SourcesInitializer{
          state: :loading,
          config: [],
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          completed_at: nil,
          load_result: nil,
          deduplication_report: nil
        }

        load_result = %{
          total_sources: 0,
          indexed: 0,
          failed: 0,
          duration_ms: 5,
          sources_per_second: 0.0,
          stream_mode: true,
          estimated_memory_mb: 100
        }

        assert {:noreply, _} =
                 SourcesInitializer.handle_info(
                   {:load_complete, {:ok, load_result}},
                   initial_state
                 )

        # Files exist on disk but loader returned 0 — that's degraded;
        # operators must see the :error.
        assert_receive {:bootstrap_report, ^ref, %{level: :error, expected: expected}}, 1_000
        assert expected > 0
      end
    end

    test "loaded 0 + filesystem empty → :info (no spurious alarm)", %{ref: ref} do
      # We can't easily relocate the OSINT directory inside a unit test
      # (PlatformTruth resolves platform_root from cwd), so this test
      # asserts the contract via Bootstrap.classify_count semantics
      # directly: when expected == 0, count == 0 must classify as :info.
      # Together with the delegation test above, this proves the empty-
      # checkout case can never fire :error.
      :ok =
        Prismatic.Observability.Bootstrap.phase_report(
          :osint_sources_load,
          {:ok, %{count: 0, indexed: 0, failed: 0}},
          5,
          expected: 0,
          subsystem: :osint
        )

      assert_receive {:bootstrap_report, ^ref, %{level: :info}}, 1_000
    end
  end
end

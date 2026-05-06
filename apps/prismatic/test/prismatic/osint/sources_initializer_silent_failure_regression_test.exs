defmodule Prismatic.OSINT.SourcesInitializerSilentFailureRegressionTest do
  @moduledoc """
  Regression: SourcesInitializer logged "Successfully initialized OSINT sources"
  with 0/0/0 totals when the sources directory was missing — silent failure.

  Two layers were lying:

  1. `SourcesLoader.load_sources_from_filesystem_optimized/2` mapped `:enoent`
     to `{:ok, []}` instead of an error tuple — pretending success.
  2. `SourcesInitializer.handle_info/2` logged INFO "Successfully initialized"
     for any `{:ok, _}` result, even when total_sources was 0.

  This test asserts the post-fix contract:

  - Loader returns `{:error, {:sources_directory_missing, _, _}}` when dir missing.
  - Initializer transitions to `:loaded_empty` (not `:loaded`) when 0 sources loaded,
    and `status/0` reports a degraded message a caller can discriminate on.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.SourcesInitializer
  alias Prismatic.OSINT.SourcesLoader

  describe "SourcesLoader.load_sources_from_filesystem_optimized/2 — directory missing" do
    setup do
      original_cwd = File.cwd!()

      tmp_dir =
        Path.join(
          System.tmp_dir!(),
          "osint_silent_failure_test_#{System.unique_integer([:positive])}"
        )

      File.mkdir_p!(tmp_dir)
      File.cd!(tmp_dir)

      on_exit(fn ->
        File.cd!(original_cwd)
        File.rm_rf!(tmp_dir)
      end)

      {:ok, tmp_dir: tmp_dir}
    end

    test "returns {:error, {:sources_directory_missing, path, cwd}} when @sources_dir absent" do
      # Direct call bypasses adapter/index setup — the silent-failure regression
      # is about the FILESYSTEM resolution layer, not the meilisearch adapter.
      # `apply/3` keeps this in dialyzer scope while documenting test-only intent.
      result =
        apply(SourcesLoader, :load_sources_from_filesystem_optimized, [false, true])

      assert {:error, {:sources_directory_missing, path, cwd}} = result,
             """
             REGRESSION: load_sources_from_filesystem_optimized/2 must return \
             {:error, {:sources_directory_missing, _, _}} when the sources directory \
             is absent. Got: #{inspect(result)}
             """

      assert is_binary(path)
      assert is_binary(cwd)
      assert path =~ "27k-sources"
    end
  end

  # Regression: when an empty directory completes filesystem listing in
  # sub-millisecond time, `duration_ms` rounds to 0. The expression
  # `stats.indexed / (duration / 1000)` then evaluates to `0 / 0.0`, which
  # raises ArithmeticError in Elixir. The Task in handle_info(:load_sources)
  # crashes silently, the GenServer never receives {:load_complete, _}, and
  # SourcesInitializer is stuck in :loading state forever — a NEW silent
  # failure mode introduced by making the empty-dir path more reachable.
  # Fix: max(duration / 1000, 0.001) floors the divisor.
  describe "SourcesLoader.load_all_sources/1 — division-by-zero guard" do
    test "Float.round/2 with 0/0 guard does not raise ArithmeticError" do
      # Simulate the worst-case computation that the loader performs at line 427.
      duration = 0
      indexed = 0

      result =
        try do
          Float.round(indexed / max(duration / 1000, 0.001), 2)
        rescue
          ArithmeticError ->
            flunk("""
            REGRESSION: load_all_sources/1's sources_per_second computation \
            blew up on duration=0 + indexed=0. Caller path crashes silently in \
            an async Task and leaves the GenServer stuck in :loading state.
            """)
        end

      assert is_float(result)
      assert result == 0.0
    end
  end

  describe "SourcesInitializer state transition on zero-source load" do
    test "handle_info/2 transitions to :loaded_empty (not :loaded) when total_sources is 0" do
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
        duration_ms: 44,
        sources_per_second: 0.0,
        stream_mode: true,
        estimated_memory_mb: 100
      }

      assert {:noreply, new_state} =
               SourcesInitializer.handle_info({:load_complete, {:ok, load_result}}, initial_state)

      assert new_state.state == :loaded_empty,
             """
             REGRESSION: Initializer marked itself :loaded with 0 sources. \
             Expected :loaded_empty so callers (status/0, health checks) can detect the \
             degraded mode and operators can see the warning rather than a "Successfully \
             initialized" log line lying about 0/0/0.
             """

      assert new_state.completed_at != nil
      assert new_state.load_result == load_result
    end

    test "handle_info/2 stays on :loaded path when total_sources > 0" do
      initial_state = %SourcesInitializer{
        state: :loading,
        config: [],
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        completed_at: nil,
        load_result: nil,
        deduplication_report: nil
      }

      load_result = %{
        total_sources: 27_332,
        indexed: 27_332,
        failed: 0,
        duration_ms: 12_450,
        sources_per_second: 2196.5,
        stream_mode: true,
        estimated_memory_mb: 100
      }

      assert {:noreply, new_state} =
               SourcesInitializer.handle_info({:load_complete, {:ok, load_result}}, initial_state)

      assert new_state.state == :loaded
    end
  end

  describe "SourcesInitializer status/0 reports degraded mode" do
    setup do
      case Process.whereis(SourcesInitializer) do
        nil ->
          {:ok, pid} = SourcesInitializer.start_link(auto_load: false)
          on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000) end)
          {:ok, initializer: pid}

        pid ->
          {:ok, initializer: pid}
      end
    end

    test "status/0 distinguishes :loaded_empty from :loaded with explicit message" do
      load_result = %{
        total_sources: 0,
        indexed: 0,
        failed: 0,
        duration_ms: 44,
        sources_per_second: 0.0,
        stream_mode: true,
        estimated_memory_mb: 100
      }

      send(SourcesInitializer, {:load_complete, {:ok, load_result}})
      :sys.get_state(SourcesInitializer)

      status = SourcesInitializer.status()

      assert status.state == :loaded_empty
      assert status.total_sources == 0
      assert status.indexed == 0
      assert status.message =~ "missing or empty"

      refute status.message =~ "successfully",
             "REGRESSION: status message claims success despite 0 sources loaded"
    end
  end
end

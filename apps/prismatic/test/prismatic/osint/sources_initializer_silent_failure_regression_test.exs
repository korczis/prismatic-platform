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

  describe "SourcesLoader.load_all_sources/1 — directory missing" do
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

    test "returns {:error, {:sources_directory_missing, _, _}} instead of {:ok, []}" do
      result = SourcesLoader.load_all_sources(progress: false)

      case result do
        {:error, {:sources_directory_missing, path, cwd}} ->
          assert is_binary(path)
          assert is_binary(cwd)
          assert path =~ "27k-sources"

        {:error, _other_error} ->
          # Acceptable: adapter/index errors fire before filesystem check.
          # The contract under test is "no silent {:ok, %{total_sources: 0}}".
          :ok

        {:ok, %{total_sources: 0}} ->
          flunk("""
          REGRESSION: SourcesLoader returned {:ok, %{total_sources: 0}} when sources \
          directory was missing. Expected {:error, {:sources_directory_missing, _, _}} \
          (or any other {:error, _}), to surface the failure to callers.
          """)

        {:ok, other} ->
          flunk("Unexpected success shape with missing dir: #{inspect(other)}")
      end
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

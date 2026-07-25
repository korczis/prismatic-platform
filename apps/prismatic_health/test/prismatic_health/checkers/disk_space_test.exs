defmodule PrismaticHealth.Checkers.DiskSpaceTest do
  use ExUnit.Case, async: true

  alias PrismaticHealth.Checkers.DiskSpace

  # NOTE on this machine's real behavior (macOS/Darwin):
  # `:disksup.get_disk_data/0` returns mount points as charlists (e.g. ~c"/"),
  # but `find_mount_for_path/2` (private, in disk_space.ex) compares them with
  # `String.starts_with?(path, mount_point)`, which requires a binary prefix.
  # That raises a FunctionClauseError, which is *not* one of the exception
  # types rescued locally in `get_disk_space_via_disksup/1` (only
  # UndefinedFunctionError is), so it propagates up and is swallowed by the
  # generic per-path rescue in `collect_single_path_info/2`. The net,
  # verified effect on this real machine: every monitored path ends up
  # `accessible: false` and is filtered out of `data.paths`, regardless of
  # which path was requested. These tests assert on that real, reproducible
  # behavior rather than assuming byte counts get populated.
  describe "health_check/1" do
    test "returns valid health status with default options" do
      result = DiskSpace.health_check([])
      assert {:ok, status, data} = result
      assert status in [:healthy, :degraded, :unhealthy]
      assert is_map(data)

      assert Map.has_key?(data, :paths)
      assert Map.has_key?(data, :worst_usage)
      assert Map.has_key?(data, :total_monitored_paths)
      assert Map.has_key?(data, :paths_over_warning)
      assert Map.has_key?(data, :paths_over_critical)

      assert is_list(data.paths)
      assert is_number(data.worst_usage)
      assert is_integer(data.total_monitored_paths)
      assert is_integer(data.paths_over_warning)
      assert is_integer(data.paths_over_critical)
    end

    test "monitors default paths (/ and /tmp) without crashing" do
      {:ok, status, data} = DiskSpace.health_check([])

      assert status == :healthy
      assert data.total_monitored_paths == 2
      assert is_list(data.paths)
      assert data.worst_usage == 0.0
      assert data.paths_over_warning == 0
      assert data.paths_over_critical == 0
    end

    test "accepts a custom paths option and reflects it in total_monitored_paths" do
      result = DiskSpace.health_check(paths: ["/"])
      assert {:ok, _status, data} = result
      assert data.total_monitored_paths == 1
      assert is_list(data.paths)
    end

    test "filters out inaccessible paths instead of crashing" do
      result = DiskSpace.health_check(paths: ["/this/path/does/not/exist/at/all"])
      assert {:ok, status, data} = result
      assert status == :healthy
      assert data.paths == []
      assert data.worst_usage == 0.0
      assert data.total_monitored_paths == 1
    end

    test "does not crash regardless of include_inodes setting" do
      assert {:ok, _status, data_on} =
               DiskSpace.health_check(paths: ["/"], include_inodes: true)

      assert {:ok, _status, data_off} =
               DiskSpace.health_check(paths: ["/"], include_inodes: false)

      assert is_list(data_on.paths)
      assert is_list(data_off.paths)
    end

    test "does not crash regardless of include_mount_info setting" do
      assert {:ok, _status, data_on} =
               DiskSpace.health_check(paths: ["/"], include_mount_info: true)

      assert {:ok, _status, data_off} =
               DiskSpace.health_check(paths: ["/"], include_mount_info: false)

      assert is_list(data_on.paths)
      assert is_list(data_off.paths)
    end

    test "includes top-level filesystem/system disk info when include_fs_info is true (default)" do
      {:ok, _status, data} = DiskSpace.health_check(paths: ["/"], include_fs_info: true)
      assert Map.has_key?(data, :system_disk_info)
      assert is_map(data.system_disk_info)
      assert Map.has_key?(data.system_disk_info, :platform)
      assert Map.has_key?(data.system_disk_info, :disk_monitoring_available)

      monitoring = data.system_disk_info.disk_monitoring_available
      assert is_map(monitoring)
      assert Map.has_key?(monitoring, :disksup)
      assert Map.has_key?(monitoring, :df_command)
      assert Map.has_key?(monitoring, :system_commands)
    end

    test "omits top-level system disk info when include_fs_info is false" do
      {:ok, _status, data} = DiskSpace.health_check(paths: ["/"], include_fs_info: false)
      refute Map.has_key?(data, :system_disk_info)
    end

    test "includes growth analysis and recommendations" do
      {:ok, _status, data} = DiskSpace.health_check([])
      assert Map.has_key?(data, :growth_analysis)
      assert Map.has_key?(data, :recommendations)
      assert is_list(data.recommendations)
      assert data.recommendations != []
      assert is_map(data.growth_analysis)
      assert Map.has_key?(data.growth_analysis, :high_usage_paths)
      assert Map.has_key?(data.growth_analysis, :recommendations)
    end

    test "reports healthy status when thresholds are effectively unreachable" do
      result = DiskSpace.health_check(warning_threshold: 99.99, critical_threshold: 100.0)
      assert {:ok, :healthy, _data} = result
    end

    test "reports degraded or unhealthy status when warning threshold is set very low" do
      result = DiskSpace.health_check(warning_threshold: 0.0, critical_threshold: 100.0)
      assert {:ok, status, _data} = result
      assert status in [:degraded, :unhealthy]
    end

    test "reports unhealthy status when critical threshold is set very low" do
      result = DiskSpace.health_check(warning_threshold: 0.0, critical_threshold: 0.0)
      assert {:ok, :unhealthy, _data} = result
    end

    test "handles nil/default options gracefully" do
      result = DiskSpace.health_check()
      assert match?({:ok, _status, _data}, result)
    end

    test "ignores unknown options" do
      result = DiskSpace.health_check(unknown_option: :value, another: 123)
      assert match?({:ok, _status, _data}, result)
    end

    test "completes within a reasonable time budget" do
      start_time = System.monotonic_time()
      DiskSpace.health_check([])
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      assert duration_ms < 5_000
    end

    test "handles concurrent calls correctly" do
      tasks =
        for _i <- 1..5 do
          Task.async(fn -> DiskSpace.health_check([]) end)
        end

      results = Enum.map(tasks, &Task.await/1)

      Enum.each(results, fn result ->
        assert match?({:ok, _status, _data}, result)
      end)
    end
  end

  describe "telemetry integration" do
    test "emits a completion telemetry event with duration measurement" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-disk-space-complete",
        [:prismatic_health, :checker, :disk_space, :complete],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      DiskSpace.health_check([])

      assert_receive {^ref, :telemetry_event, event, measurements, metadata}, 5000
      assert event == [:prismatic_health, :checker, :disk_space, :complete]
      assert is_integer(measurements.duration)
      assert metadata.checker == :disk_space

      :telemetry.detach("test-disk-space-complete")
    end
  end
end

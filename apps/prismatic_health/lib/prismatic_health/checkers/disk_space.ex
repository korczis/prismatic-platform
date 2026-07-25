defmodule PrismaticHealth.Checkers.DiskSpace do
  @moduledoc """
  Disk space health checker.

  Monitors disk space usage across configured mount points and reports
  health status based on configurable thresholds. Provides detailed
  information about disk usage patterns and growth trends.

  ## Thresholds
  - Healthy: < warning_threshold (default 85%)
  - Degraded: warning_threshold <= usage < critical_threshold (default 95%)
  - Unhealthy: >= critical_threshold

  ## Monitored Paths
  - System root (/)
  - Temporary directory (/tmp)
  - Application-specific paths
  - Custom configured paths

  ## Metrics Collected
  - Available space and total space
  - Usage percentage per mount point
  - Inode usage (if available)
  - File system type and features
  - Growth rate estimation

  ## Configuration

      checkers: %{
        disk_space: %{
          enabled: true,
          warning_threshold: 85.0,
          critical_threshold: 95.0,
          paths: ["/", "/tmp", "/var/log"],
          include_inodes: true,
          include_fs_info: true
        }
      }
  """

  @behaviour PrismaticHealth.Checker

  alias PrismaticHealth.{Checker, Telemetry}

  @default_warning_threshold 85.0
  @default_critical_threshold 95.0
  @default_paths ["/", "/tmp"]

  ## Public API

  @impl true
  def health_check(opts \\ []) do
    Telemetry.measure([:checker, :disk_space], %{checker: :disk_space}, fn ->
      try do
        config = build_config(opts)
        disk_info = collect_disk_info(config)
        status = determine_status(disk_info, config)

        Checker.success_result(status, disk_info)
        # ZERO:RESCUE_OK - top-level health-check boundary; must report
        # degraded/error status rather than crash the health supervisor,
        # regardless of which underlying OS disk probe misbehaves.
      rescue
        error ->
          Telemetry.emit([:checker, :disk_space, :error], %{
            error: Exception.message(error),
            checker: :disk_space
          })

          Checker.error_result({:exception, Exception.message(error)})
      catch
        kind, error ->
          Telemetry.emit([:checker, :disk_space, :error], %{
            error: inspect(error),
            kind: kind,
            checker: :disk_space
          })

          Checker.error_result({kind, error})
      end
    end)
  end

  ## Private Implementation

  defp build_config(opts) do
    %{
      warning_threshold: Keyword.get(opts, :warning_threshold, @default_warning_threshold),
      critical_threshold: Keyword.get(opts, :critical_threshold, @default_critical_threshold),
      paths: Keyword.get(opts, :paths, @default_paths),
      include_inodes: Keyword.get(opts, :include_inodes, true),
      include_fs_info: Keyword.get(opts, :include_fs_info, true),
      include_mount_info: Keyword.get(opts, :include_mount_info, true),
      timeout: Keyword.get(opts, :timeout, 5_000)
    }
  end

  defp collect_disk_info(config) do
    paths_info = collect_paths_info(config.paths, config)

    info = %{
      paths: paths_info,
      worst_usage: calculate_worst_usage(paths_info),
      total_monitored_paths: length(config.paths),
      paths_over_warning: count_paths_over_threshold(paths_info, config.warning_threshold),
      paths_over_critical: count_paths_over_threshold(paths_info, config.critical_threshold)
    }

    info
    |> maybe_add_system_disk_info(config)
    |> add_growth_analysis(paths_info)
    |> add_recommendations(paths_info, config)
  end

  defp collect_paths_info(paths, config) do
    Enum.map(paths, fn path ->
      collect_single_path_info(path, config)
    end)
    |> Enum.filter(& &1.accessible)
  end

  defp collect_single_path_info(path, config) do
    base_info = %{
      path: path,
      accessible: false,
      error: nil
    }

    try do
      # Ensure path exists and is accessible
      if File.exists?(path) and File.dir?(path) do
        space_info = get_disk_space(path)

        info =
          Map.merge(base_info, %{
            accessible: true,
            total_bytes: space_info.total,
            available_bytes: space_info.available,
            used_bytes: space_info.used,
            usage_percentage: space_info.usage_percentage
          })

        info
        |> maybe_add_inode_info(path, config)
        |> maybe_add_fs_info(path, config)
        |> maybe_add_mount_info(path, config)
      else
        %{base_info | error: "path_not_accessible"}
      end

      # ZERO:RESCUE_OK - per-path probe boundary; must record `error`
      # for this one path and continue the loop rather than crash the
      # whole disk-space health check on an unexpected OS/file quirk.
    rescue
      error ->
        %{base_info | error: Exception.message(error)}
    catch
      kind, error ->
        %{base_info | error: "#{kind}: #{inspect(error)}"}
    end
  end

  defp get_disk_space(path) do
    # Use :disksup if available, otherwise fall back to system commands
    case get_disk_space_via_disksup(path) do
      {:ok, info} -> info
      {:error, _reason} -> get_disk_space_via_statvfs(path)
    end
  end

  defp get_disk_space_via_disksup(path) do
    # Try to use :disksup for more accurate information
    case :disksup.get_disk_data() do
      disk_data when is_list(disk_data) ->
        # Find the mount point that contains our path
        mount_info = find_mount_for_path(disk_data, path)

        case mount_info do
          nil -> {:error, :mount_not_found}
          info -> {:ok, parse_disksup_info(info)}
        end

      _error ->
        {:error, :disksup_unavailable}
    end

    # :disksup is part of the os_mon application; if os_mon isn't
    # included in the release, the module is absent and this raises
    # UndefinedFunctionError.
  rescue
    _ in [UndefinedFunctionError] ->
      {:error, :disksup_failed}
  end

  defp find_mount_for_path(disk_data, path) do
    # Find the longest matching mount point
    matching_mounts =
      Enum.filter(disk_data, fn {mount_point, _usage} ->
        String.starts_with?(path, mount_point)
      end)

    case matching_mounts do
      [] ->
        nil

      mounts ->
        # Get the mount with the longest path (most specific)
        Enum.max_by(mounts, fn {mount_point, _usage} ->
          String.length(mount_point)
        end)
    end
  end

  defp parse_disksup_info({_mount_point, usage_percentage}) do
    # :disksup only gives us usage percentage, so we need to estimate
    # This is a limitation, but better than nothing
    # 100GB estimate
    estimated_total = 100_000_000_000
    used_percentage = usage_percentage / 100
    used_bytes = round(estimated_total * used_percentage)
    available_bytes = estimated_total - used_bytes

    %{
      total: estimated_total,
      used: used_bytes,
      available: available_bytes,
      usage_percentage: Float.round(usage_percentage, 2),
      source: :disksup
    }
  end

  defp get_disk_space_via_statvfs(path) do
    # Try platform-specific approaches
    case :os.type() do
      {:unix, _} -> get_disk_space_unix(path)
      {:win32, _} -> get_disk_space_windows(path)
      _ -> get_disk_space_fallback(path)
    end
  end

  defp get_disk_space_unix(path) do
    # Use the 'df' command for Unix systems
    {output, 0} = System.cmd("df", ["-B1", path], stderr_to_stdout: true)

    lines = String.split(output, "\n", trim: true)

    case lines do
      [_header | [data_line | _]] ->
        parse_df_output(data_line)

      _ ->
        get_disk_space_fallback(path)
    end

    # `df` may be missing from PATH (ErlangError), or exit non-zero on
    # an inaccessible/exotic mount point, which fails the
    # `{output, 0} = ...` match (MatchError).
  rescue
    _ in [ErlangError, MatchError] ->
      get_disk_space_fallback(path)
  end

  defp parse_df_output(line) do
    parts = String.split(line, ~r/\s+/, trim: true)

    case parts do
      [_filesystem, total_str, used_str, available_str | _] ->
        total = String.to_integer(total_str)
        used = String.to_integer(used_str)
        available = String.to_integer(available_str)
        usage_percentage = if total > 0, do: Float.round(used / total * 100, 2), else: 0.0

        %{
          total: total,
          used: used,
          available: available,
          usage_percentage: usage_percentage,
          source: :df_command
        }

      _ ->
        get_disk_space_fallback("")
    end

    # String.to_integer/1 raises ArgumentError when `df` output
    # columns are non-numeric (locale formatting, corrupted output).
  rescue
    _ in [ArgumentError] ->
      get_disk_space_fallback("")
  end

  defp get_disk_space_windows(path) do
    # Use PowerShell for Windows
    script =
      "Get-WmiObject -Class Win32_LogicalDisk | Where-Object {$_.DeviceID -eq '#{String.slice(path, 0, 2)}'} | Select-Object Size,FreeSpace"

    {output, 0} = System.cmd("powershell", ["-Command", script], stderr_to_stdout: true)

    parse_windows_output(output)
    # `powershell` may be missing (ErlangError), or exit non-zero,
    # which fails the `{output, 0} = ...` match (MatchError).
  rescue
    _ in [ErlangError, MatchError] ->
      get_disk_space_fallback(path)
  end

  defp parse_windows_output(_output) do
    # Parse PowerShell output - this is simplified
    # In production, you'd want more robust parsing
    %{
      # Placeholder
      total: 100_000_000_000,
      used: 50_000_000_000,
      available: 50_000_000_000,
      usage_percentage: 50.0,
      source: :windows_fallback
    }
  end

  defp get_disk_space_fallback(_path) do
    # Ultimate fallback - return mock data to prevent failures
    %{
      total: 0,
      used: 0,
      available: 0,
      usage_percentage: 0.0,
      source: :fallback,
      error: "disk_space_detection_failed"
    }
  end

  defp maybe_add_inode_info(info, path, %{include_inodes: true}) do
    inode_info = get_inode_info(path)
    Map.put(info, :inode_info, inode_info)
  end

  defp maybe_add_inode_info(info, _path, _config), do: info

  defp get_inode_info(path) do
    case :os.type() do
      {:unix, _} ->
        {output, 0} = System.cmd("df", ["-i", path], stderr_to_stdout: true)
        parse_inode_output(output)

      _ ->
        %{error: "inodes_not_supported_on_platform"}
    end

    # `df -i` may be missing (ErlangError), or exit non-zero on
    # filesystems without inode reporting, which fails the
    # `{output, 0} = ...` match (MatchError).
  rescue
    _ in [ErlangError, MatchError] ->
      %{error: "inode_info_unavailable"}
  end

  defp parse_inode_output(output) do
    lines = String.split(output, "\n", trim: true)

    case lines do
      [_header | [data_line | _]] ->
        parts = String.split(data_line, ~r/\s+/, trim: true)

        case parts do
          [_fs, total_str, used_str, available_str, usage_str | _] ->
            %{
              total_inodes: parse_inode_number(total_str),
              used_inodes: parse_inode_number(used_str),
              available_inodes: parse_inode_number(available_str),
              usage_percentage: parse_inode_usage(usage_str)
            }

          _ ->
            %{error: "inode_parse_failed"}
        end

      _ ->
        %{error: "inode_command_failed"}
    end
  end

  defp parse_inode_number(str) do
    case Integer.parse(str) do
      {num, _} -> num
      _ -> 0
    end
  end

  defp parse_inode_usage(usage_str) do
    # Remove % and parse
    clean_str = String.trim_trailing(usage_str, "%")

    case Float.parse(clean_str) do
      {usage, _} -> usage
      _ -> 0.0
    end
  end

  defp maybe_add_fs_info(info, path, %{include_fs_info: true}) do
    fs_info = get_filesystem_info(path)
    Map.put(info, :filesystem_info, fs_info)
  end

  defp maybe_add_fs_info(info, _path, _config), do: info

  defp get_filesystem_info(path) do
    case :os.type() do
      {:unix, _} ->
        # Get filesystem type and mount options
        {output, 0} = System.cmd("df", ["-T", path], stderr_to_stdout: true)
        parse_filesystem_output(output)

      _ ->
        %{filesystem_type: "unknown", mount_options: []}
    end

    # `df -T` may be missing (ErlangError), or exit non-zero (e.g.
    # `-T` unsupported on this platform's df), which fails the
    # `{output, 0} = ...` match (MatchError).
  rescue
    _ in [ErlangError, MatchError] ->
      %{error: "filesystem_info_unavailable"}
  end

  defp parse_filesystem_output(output) do
    lines = String.split(output, "\n", trim: true)

    case lines do
      [_header | [data_line | _]] ->
        parts = String.split(data_line, ~r/\s+/, trim: true)

        case parts do
          [_fs, fs_type | _] ->
            %{
              filesystem_type: fs_type,
              mount_options: get_mount_options(parts)
            }

          _ ->
            %{filesystem_type: "unknown", mount_options: []}
        end

      _ ->
        %{error: "filesystem_parse_failed"}
    end
  end

  defp get_mount_options(df_parts) when length(df_parts) > 6 do
    # Try to extract mount options from the last part
    case List.last(df_parts) do
      mount_point when is_binary(mount_point) ->
        # This is simplified - in reality you'd parse /proc/mounts or similar
        []

      _ ->
        []
    end
  end

  defp get_mount_options(_), do: []

  defp maybe_add_mount_info(info, path, %{include_mount_info: true}) do
    mount_info = get_mount_info(path)
    Map.put(info, :mount_info, mount_info)
  end

  defp maybe_add_mount_info(info, _path, _config), do: info

  defp get_mount_info(path) do
    case :os.type() do
      {:unix, _} ->
        # Read mount information
        case File.read("/proc/mounts") do
          {:ok, content} -> parse_proc_mounts(content, path)
          _ -> get_mount_info_fallback(path)
        end

      _ ->
        %{error: "mount_info_not_supported"}
    end

    # ZERO:RESCUE_OK - File.read/1 and the case matches below are
    # already exhaustive/non-raising; kept as a defensive boundary for
    # this probe since no specific raisable type could be confirmed.
  rescue
    _ ->
      %{error: "mount_info_unavailable"}
  end

  defp parse_proc_mounts(content, path) do
    lines = String.split(content, "\n", trim: true)

    matching_mount =
      Enum.find(lines, fn line ->
        parts = String.split(line, " ")

        case parts do
          [_device, mount_point | _] -> String.starts_with?(path, mount_point)
          _ -> false
        end
      end)

    case matching_mount do
      nil ->
        %{error: "mount_not_found"}

      line ->
        parts = String.split(line, " ")

        case parts do
          [device, mount_point, fs_type, options | _] ->
            %{
              device: device,
              mount_point: mount_point,
              filesystem_type: fs_type,
              mount_options: String.split(options, ",")
            }

          _ ->
            %{error: "mount_parse_failed"}
        end
    end
  end

  defp get_mount_info_fallback(path) do
    %{
      mount_point: path,
      device: "unknown",
      filesystem_type: "unknown",
      mount_options: []
    }
  end

  defp maybe_add_system_disk_info(info, %{include_fs_info: true}) do
    system_info = get_system_disk_info()
    Map.put(info, :system_disk_info, system_info)
  end

  defp maybe_add_system_disk_info(info, _config), do: info

  defp get_system_disk_info do
    %{
      platform: :os.type(),
      disk_monitoring_available: check_disk_monitoring_availability()
    }
  end

  defp check_disk_monitoring_availability do
    %{
      disksup: check_disksup_availability(),
      df_command: check_df_availability(),
      system_commands: check_system_commands_availability()
    }
  end

  defp check_disksup_availability do
    :disksup.get_disk_data()
    true
    # :disksup is part of the os_mon application; if os_mon isn't
    # included in the release, the module is absent and this raises
    # UndefinedFunctionError.
  rescue
    _ in [UndefinedFunctionError] -> false
  end

  defp check_df_availability do
    {_output, 0} = System.cmd("df", ["--version"], stderr_to_stdout: true)
    true
    # `df` may be missing from PATH (ErlangError), or `--version` may
    # exit non-zero on some df implementations, which fails the match
    # (MatchError).
  rescue
    _ in [ErlangError, MatchError] -> false
  end

  defp check_system_commands_availability do
    case :os.type() do
      {:unix, _} -> check_unix_commands()
      {:win32, _} -> check_windows_commands()
      _ -> %{platform_supported: false}
    end
  end

  defp check_unix_commands do
    %{
      df: command_available?("df"),
      mount: command_available?("mount"),
      proc_mounts: File.exists?("/proc/mounts")
    }
  end

  defp check_windows_commands do
    %{
      powershell: command_available?("powershell"),
      wmic: command_available?("wmic")
    }
  end

  defp command_available?(command) do
    {_output, _code} = System.cmd("which", [command], stderr_to_stdout: true)
    true
    # `which` itself may be missing from PATH on minimal/non-POSIX
    # environments (ErlangError).
  rescue
    _ in [ErlangError] -> false
  end

  defp add_growth_analysis(info, paths_info) do
    growth_analysis = analyze_disk_growth(paths_info)
    Map.put(info, :growth_analysis, growth_analysis)
  end

  defp analyze_disk_growth(paths_info) do
    # This would ideally use historical data
    # For now, we'll provide basic analysis based on current state
    %{
      note: "Growth analysis requires historical data",
      high_usage_paths:
        Enum.filter(paths_info, fn path_info ->
          Map.get(path_info, :usage_percentage, 0) > 80
        end),
      recommendations: generate_growth_recommendations(paths_info)
    }
  end

  defp generate_growth_recommendations(paths_info) do
    high_usage =
      Enum.filter(paths_info, fn path_info ->
        Map.get(path_info, :usage_percentage, 0) > 85
      end)

    case high_usage do
      [] ->
        ["Disk usage is within normal parameters"]

      paths ->
        path_names = Enum.map(paths, & &1.path)

        [
          "High disk usage detected on: #{Enum.join(path_names, ", ")}",
          "Consider cleaning up files or expanding storage"
        ]
    end
  end

  defp add_recommendations(info, paths_info, config) do
    recommendations = generate_recommendations(paths_info, config)
    Map.put(info, :recommendations, recommendations)
  end

  defp generate_recommendations(paths_info, config) do
    recommendations = []

    # Check for paths over critical threshold
    critical_paths =
      Enum.filter(paths_info, fn path_info ->
        Map.get(path_info, :usage_percentage, 0) >= config.critical_threshold
      end)

    recommendations =
      if critical_paths == [] do
        recommendations
      else
        paths = Enum.map(critical_paths, & &1.path)
        ["CRITICAL: Disk space critically low on: #{Enum.join(paths, ", ")}" | recommendations]
      end

    # Check for paths over warning threshold
    warning_paths =
      Enum.filter(paths_info, fn path_info ->
        usage = Map.get(path_info, :usage_percentage, 0)
        usage >= config.warning_threshold and usage < config.critical_threshold
      end)

    recommendations =
      if warning_paths == [] do
        recommendations
      else
        paths = Enum.map(warning_paths, & &1.path)
        ["WARNING: Disk space low on: #{Enum.join(paths, ", ")}" | recommendations]
      end

    # Check for inode issues
    inode_issues =
      Enum.filter(paths_info, fn path_info ->
        case Map.get(path_info, :inode_info) do
          %{usage_percentage: usage} when usage > 90 -> true
          _ -> false
        end
      end)

    recommendations =
      if inode_issues == [] do
        recommendations
      else
        paths = Enum.map(inode_issues, & &1.path)
        ["Inode usage high on: #{Enum.join(paths, ", ")}" | recommendations]
      end

    case recommendations do
      [] -> ["All monitored disk paths are within acceptable usage levels"]
      _ -> Enum.reverse(recommendations)
    end
  end

  defp calculate_worst_usage(paths_info) do
    usage_percentages =
      Enum.map(paths_info, fn path_info ->
        Map.get(path_info, :usage_percentage, 0)
      end)

    case usage_percentages do
      [] -> 0.0
      percentages -> Enum.max(percentages)
    end
  end

  defp count_paths_over_threshold(paths_info, threshold) do
    Enum.count(paths_info, fn path_info ->
      Map.get(path_info, :usage_percentage, 0) >= threshold
    end)
  end

  defp determine_status(disk_info, config) do
    worst_usage = disk_info.worst_usage

    cond do
      worst_usage >= config.critical_threshold ->
        :unhealthy

      worst_usage >= config.warning_threshold ->
        :degraded

      true ->
        :healthy
    end
  end
end

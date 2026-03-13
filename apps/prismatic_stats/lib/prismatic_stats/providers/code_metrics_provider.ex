defmodule PrismaticStats.Providers.CodeMetricsProvider do
  @moduledoc """
  Dynamic code metrics statistics provider.

  Automatically calculates:
  - Total lines of code across all .ex/.exs files
  - Umbrella application count
  - Mix task count
  - Compilation status and warnings
  - Test coverage metrics

  ## NMND/NWB Compliance
  - NO hardcoded LOC or app counts
  - Real-time calculation from file system
  - Automatic compilation status detection

  Eliminates need for manual LOC updates in platform documentation.
  """

  use PrismaticStats.Provider

  require Logger

  def get_statistics do
    %{
      "total_loc" => calculate_total_loc(),
      "elixir_files_count" => count_elixir_files(),
      "apps_count" => count_umbrella_apps(),
      "prismatic_apps_count" => count_prismatic_apps(),
      "mix_tasks_count" => count_mix_tasks(),
      "compilation_status" => get_compilation_status(),
      "compilation_warnings" => count_compilation_warnings(),
      "test_files_count" => count_test_files(),
      "calculation_timestamp" => timestamp_now()
    }
  end

  def get_refresh_interval, do: 120_000  # Refresh every 2 minutes

  ## Private Implementation

  defp calculate_total_loc do
    elixir_pattern = Path.join([project_root(), "**", "*.{ex,exs}"])

    Path.wildcard(elixir_pattern, match_dot: false)
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&count_lines_in_file/1)
    |> Enum.sum()
  end

  defp count_lines_in_file(file_path) do
    try do
      File.stream!(file_path)
      |> Stream.map(&String.trim/1)
      |> Stream.reject(&(&1 == ""))  # Skip empty lines
      |> Enum.count()
    rescue
      _ -> 0
    end
  end

  defp count_elixir_files do
    elixir_pattern = Path.join([project_root(), "**", "*.{ex,exs}"])
    safe_file_count(elixir_pattern)
  end

  defp count_umbrella_apps do
    apps_pattern = Path.join([project_root(), "apps", "*"])

    Path.wildcard(apps_pattern)
    |> Enum.filter(&File.dir?/1)
    |> Enum.filter(&has_mix_exs?/1)
    |> length()
  end

  defp count_prismatic_apps do
    apps_pattern = Path.join([project_root(), "apps", "prismatic_*"])

    Path.wildcard(apps_pattern)
    |> Enum.filter(&File.dir?/1)
    |> Enum.filter(&has_mix_exs?/1)
    |> length()
  end

  defp count_mix_tasks do
    tasks_pattern = Path.join([project_root(), "lib", "mix", "tasks", "*.ex"])
    safe_file_count(tasks_pattern)
  end

  defp count_test_files do
    test_pattern = Path.join([project_root(), "**", "*_test.exs"])
    safe_file_count(test_pattern)
  end

  defp has_mix_exs?(app_dir) do
    mix_file = Path.join(app_dir, "mix.exs")
    File.exists?(mix_file)
  end

  defp get_compilation_status do
    try do
      case System.cmd("mix", ["compile", "--warnings-as-errors"],
                     cd: project_root(),
                     stderr_to_stdout: true) do
        {_output, 0} -> "success"
        {output, _} ->
          if String.contains?(output, "warning") do
            "warnings"
          else
            "errors"
          end
      end
    rescue
      _ -> "unknown"
    end
  end

  defp count_compilation_warnings do
    try do
      {output, _exit_code} = System.cmd("mix", ["compile"],
                                      cd: project_root(),
                                      stderr_to_stdout: true)

      output
      |> String.split("\n")
      |> Enum.count(&String.contains?(&1, "warning:"))
    rescue
      _ -> -1  # Indicates error in detection
    end
  end

  @doc """
  Get detailed application breakdown by category.
  """
  def get_app_breakdown do
    apps_dir = Path.join(project_root(), "apps")

    if File.dir?(apps_dir) do
      apps_dir
      |> File.ls!()
      |> Enum.filter(&File.dir?(Path.join(apps_dir, &1)))
      |> Enum.filter(&has_mix_exs?(Path.join(apps_dir, &1)))
      |> categorize_apps()
    else
      %{}
    end
  end

  defp categorize_apps(app_names) do
    categories = %{
      "prismatic" => Enum.filter(app_names, &String.starts_with?(&1, "prismatic_")),
      "third_party" => Enum.reject(app_names, &String.starts_with?(&1, "prismatic_"))
    }

    categories
    |> Map.put("total", length(app_names))
    |> Map.put("prismatic_count", length(categories["prismatic"]))
    |> Map.put("third_party_count", length(categories["third_party"]))
  end

  @doc """
  Get LOC breakdown by file type and directory.
  """
  def get_loc_breakdown do
    patterns = %{
      "lib" => Path.join([project_root(), "lib", "**", "*.{ex,exs}"]),
      "apps" => Path.join([project_root(), "apps", "**", "*.{ex,exs}"]),
      "test" => Path.join([project_root(), "**", "*_test.exs"]),
      "mix_tasks" => Path.join([project_root(), "lib", "mix", "tasks", "*.ex"])
    }

    Enum.reduce(patterns, %{}, fn {category, pattern}, acc ->
      loc_count = Path.wildcard(pattern, match_dot: false)
                 |> Enum.filter(&File.regular?/1)
                 |> Enum.map(&count_lines_in_file/1)
                 |> Enum.sum()

      Map.put(acc, category, loc_count)
    end)
    |> Map.put("total", calculate_total_loc())
  end
end
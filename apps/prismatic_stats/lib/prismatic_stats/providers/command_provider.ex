# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticStats.Providers.CommandProvider do
  @moduledoc """
  Dynamic command statistics provider.

  Automatically discovers and counts:
  - AIAD commands in .aiad/commands/
  - Mix tasks in lib/mix/tasks/
  - Claude skills and their categories
  - Command usage patterns and metadata

  ## NMND/NWB Compliance
  - NO hardcoded command counts
  - Real-time discovery from file system
  - Automatic categorization and analysis

  Eliminates need for manual command count updates.
  """

  use PrismaticStats.Provider

  require Logger

  def get_statistics do
    aiad_commands = discover_aiad_commands()
    mix_tasks = discover_mix_tasks()

    %{
      "aiad_commands_total" => length(aiad_commands),
      "aiad_commands_by_category" => categorize_aiad_commands(aiad_commands),
      "mix_tasks_count" => length(mix_tasks),
      "mix_tasks_by_category" => categorize_mix_tasks(mix_tasks),
      "claude_skills_count" => count_claude_skills(),
      "total_commands" => length(aiad_commands) + length(mix_tasks),
      "command_discovery_timestamp" => timestamp_now()
    }
  end

  def get_refresh_interval, do: 90_000  # Refresh every 1.5 minutes

  ## Private Implementation

  defp discover_aiad_commands do
    commands_pattern = Path.join([project_root(), ".aiad", "commands", "*.cmd.md"])

    Path.wildcard(commands_pattern)
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&{&1, read_command_metadata(&1)})
  end

  defp discover_mix_tasks do
    tasks_pattern = Path.join([project_root(), "lib", "mix", "tasks", "*.ex"])

    Path.wildcard(tasks_pattern)
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&{&1, read_mix_task_metadata(&1)})
  end

  defp read_command_metadata(file_path) do
    try do
      content = File.read!(file_path)

      %{
        name: extract_command_name(file_path),
        category: extract_command_category(content),
        description: extract_command_description(content),
        priority: extract_command_priority(content),
        last_modified: get_file_mtime(file_path)
      }
    rescue
      error ->
        Logger.warning("Failed to read command metadata from #{file_path}: #{inspect(error)}")
        %{name: extract_command_name(file_path), category: "unknown"}
    end
  end

  defp read_mix_task_metadata(file_path) do
    try do
      content = File.read!(file_path)

      %{
        name: extract_mix_task_name(file_path),
        module_name: extract_module_name(content),
        shortdoc: extract_shortdoc(content),
        category: extract_mix_task_category(content),
        last_modified: get_file_mtime(file_path)
      }
    rescue
      error ->
        Logger.warning("Failed to read mix task metadata from #{file_path}: #{inspect(error)}")
        %{name: extract_mix_task_name(file_path), category: "unknown"}
    end
  end

  defp extract_command_name(file_path) do
    file_path
    |> Path.basename()
    |> String.replace_suffix(".cmd.md", "")
  end

  defp extract_mix_task_name(file_path) do
    file_path
    |> Path.basename()
    |> String.replace_suffix(".ex", "")
  end

  defp extract_command_category(content) do
    # Extract category from command content
    cond do
      content =~ ~r/category.*:.*development/i -> "development"
      content =~ ~r/category.*:.*security/i -> "security"
      content =~ ~r/category.*:.*infrastructure/i -> "infrastructure"
      content =~ ~r/category.*:.*quality/i -> "quality"
      content =~ ~r/category.*:.*intelligence/i -> "intelligence"
      content =~ ~r/category.*:.*evolution/i -> "evolution"
      content =~ ~r/archer/i -> "archer"
      content =~ ~r/supreme/i -> "supreme"
      true -> "general"
    end
  end

  defp extract_mix_task_category(content) do
    cond do
      String.contains?(content, "stats") -> "stats"
      String.contains?(content, "quality") -> "quality"
      String.contains?(content, "archer") -> "archer"
      String.contains?(content, "evolution") -> "evolution"
      String.contains?(content, "promo") -> "promo"
      String.contains?(content, "db") -> "database"
      String.contains?(content, "test") -> "testing"
      true -> "general"
    end
  end

  defp extract_command_description(content) do
    # Try to extract description from various patterns
    case Regex.run(~r/description\s*:\s*(.+)/i, content) do
      [_, description] -> String.trim(description)
      nil ->
        # Try to extract first line after title
        content
        |> String.split("\n")
        |> Enum.drop(1)
        |> Enum.find(&(String.trim(&1) != ""))
        |> case do
          nil -> "No description"
          line -> String.trim(line)
        end
    end
  end

  defp extract_command_priority(content) do
    case Regex.run(~r/priority\s*:\s*(\w+)/i, content) do
      [_, priority] -> case String.downcase(priority) do
        "critical" -> :critical
        "high" -> :high
        "medium" -> :medium
        "low" -> :low
        other -> String.to_existing_atom(other)
      end
      nil -> :medium
    end
  end

  defp extract_module_name(content) do
    case Regex.run(~r/defmodule\s+([\w.]+)/i, content) do
      [_, module_name] -> module_name
      nil -> "Unknown"
    end
  end

  defp extract_shortdoc(content) do
    case Regex.run(~r/@shortdoc\s+"([^"]+)"/i, content) do
      [_, shortdoc] -> shortdoc
      nil -> "No description"
    end
  end

  defp categorize_aiad_commands(commands) do
    commands
    |> Enum.map(&elem(&1, 1).category)
    |> Enum.frequencies()
  end

  defp categorize_mix_tasks(tasks) do
    tasks
    |> Enum.map(&elem(&1, 1).category)
    |> Enum.frequencies()
  end

  defp count_claude_skills do
    # Count Claude skills from various sources
    skill_patterns = [
      Path.join([project_root(), ".claude", "skills", "**", "*.md"]),
      Path.join([project_root(), "skills", "*.md"])
    ]

    skill_patterns
    |> Enum.map(&safe_file_count/1)
    |> Enum.sum()
  end

  defp get_file_mtime(file_path) do
    case File.stat(file_path) do
      {:ok, %File.Stat{mtime: mtime}} -> mtime
      _ -> :unknown
    end
  end

  @doc """
  Get detailed command breakdown with metadata.
  """
  def get_detailed_command_breakdown do
    aiad_commands = discover_aiad_commands()
    mix_tasks = discover_mix_tasks()

    %{
      "aiad_commands" => %{
        "total" => length(aiad_commands),
        "by_category" => categorize_aiad_commands(aiad_commands),
        "by_priority" => categorize_by_priority(aiad_commands),
        "recent_additions" => get_recent_commands(aiad_commands, 7)  # Last 7 days
      },
      "mix_tasks" => %{
        "total" => length(mix_tasks),
        "by_category" => categorize_mix_tasks(mix_tasks),
        "by_module" => categorize_by_module(mix_tasks),
        "recent_additions" => get_recent_commands(mix_tasks, 7)
      }
    }
  end

  defp categorize_by_priority(commands) do
    commands
    |> Enum.map(&elem(&1, 1).priority)
    |> Enum.frequencies()
  end

  defp categorize_by_module(tasks) do
    tasks
    |> Enum.map(&elem(&1, 1).module_name)
    |> Enum.map(&extract_base_module/1)
    |> Enum.frequencies()
  end

  defp extract_base_module(full_module_name) when is_binary(full_module_name) do
    full_module_name
    |> String.split(".")
    |> Enum.take(2)
    |> Enum.join(".")
  end

  defp get_recent_commands(commands, days_back) do
    cutoff_time = System.os_time(:second) - (days_back * 24 * 60 * 60)

    commands
    |> Enum.filter(fn {_path, metadata} ->
      case metadata.last_modified do
        :unknown -> false
        mtime when is_tuple(mtime) ->
          :calendar.datetime_to_gregorian_seconds(mtime) >= cutoff_time
        _ -> false
      end
    end)
    |> Enum.map(&elem(&1, 1).name)
  end
end
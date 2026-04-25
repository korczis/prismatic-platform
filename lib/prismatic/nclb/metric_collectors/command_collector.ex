defmodule Prismatic.NCLB.MetricCollectors.CommandCollector do
  @moduledoc """
  Collects real-time command metrics to replace hardcoded command counts.

  Discovers and counts all types of commands in the platform:
  - AIAD commands from .aiad/commands/
  - Mix tasks from lib/mix/tasks/
  - Phoenix routes from router files
  - CLI commands from executables

  Provides evidence validation for command-related claims.
  """

  require Logger

  alias Prismatic.NCLB.ClaimRegistry.Claim

  @aiad_commands_dir ".aiad/commands"
  @mix_tasks_dir "lib/mix/tasks"
  @command_file_patterns ["*.cmd.md", "*.command.md"]
  @mix_task_patterns ["*.ex"]
  @router_patterns ["**/router.ex", "**/web/router.ex", "**/lib/**/*router*.ex"]

  def collect do
    start_time = System.monotonic_time(:millisecond)

    metrics = %{
      aiad_commands: count_aiad_commands(),
      mix_tasks: count_mix_tasks(),
      phoenix_routes: count_phoenix_routes(),
      cli_commands: count_cli_commands(),
      api_endpoints: count_api_endpoints(),
      total_commands: 0,  # Will be calculated
      command_discovery_methods: get_discovery_methods(),
      command_breakdown: %{},  # Will be populated
      collection_metadata: %{
        collected_at: DateTime.utc_now(),
        collection_time_ms: 0  # Will be updated
      }
    }

    # Calculate totals and breakdown
    total = metrics.aiad_commands + metrics.mix_tasks +
            metrics.phoenix_routes + metrics.cli_commands + metrics.api_endpoints

    breakdown = calculate_command_breakdown(metrics)

    collection_time = System.monotonic_time(:millisecond) - start_time

    %{metrics |
      total_commands: total,
      command_breakdown: breakdown,
      collection_metadata: %{
        collected_at: DateTime.utc_now(),
        collection_time_ms: collection_time
      }
    }
  end

  def validate_claim(%Claim{type: :command_count} = claim) do
    current_metrics = collect()

    case claim.id do
      "aiad_command_count" ->
        validate_command_count(claim.claimed_value, current_metrics.aiad_commands, "AIAD commands")

      "mix_task_count" ->
        validate_command_count(claim.claimed_value, current_metrics.mix_tasks, "Mix tasks")

      "phoenix_route_count" ->
        validate_command_count(claim.claimed_value, current_metrics.phoenix_routes, "Phoenix routes")

      "total_command_count" ->
        validate_command_count(claim.claimed_value, current_metrics.total_commands, "total commands")

      _ ->
        {:error, "Unknown command count claim: #{claim.id}"}
    end
  end

  def validate_claim(_claim), do: {:error, "Not a command claim"}

  # Private Functions

  defp count_aiad_commands do
    platform_root = get_platform_root()
    commands_dir = Path.join(platform_root, @aiad_commands_dir)

    if File.dir?(commands_dir) do
      @command_file_patterns
      |> Enum.flat_map(fn pattern ->
        Path.join(commands_dir, "**/" <> pattern)
        |> Path.wildcard()
      end)
      |> Enum.uniq()
      |> length()
    else
      Logger.warning("AIAD commands directory not found: #{commands_dir}")
      0
    end
  end

  defp count_mix_tasks do
    platform_root = get_platform_root()

    # Check multiple possible locations for mix tasks
    task_locations = [
      Path.join(platform_root, @mix_tasks_dir),
      Path.join(platform_root, "apps/*/lib/mix/tasks"),
      Path.join(platform_root, "apps/prismatic/lib/mix/tasks")
    ]

    task_locations
    |> Enum.flat_map(fn location ->
      @mix_task_patterns
      |> Enum.flat_map(fn pattern ->
        Path.join(location, "**/" <> pattern)
        |> Path.wildcard()
      end)
    end)
    |> Enum.filter(&is_valid_mix_task?/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_phoenix_routes do
    platform_root = get_platform_root()

    @router_patterns
    |> Enum.flat_map(fn pattern ->
      Path.join(platform_root, pattern)
      |> Path.wildcard()
    end)
    |> Enum.flat_map(&extract_routes_from_file/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_cli_commands do
    platform_root = get_platform_root()

    # Look for CLI command definitions
    cli_patterns = [
      Path.join(platform_root, "bin/*"),
      Path.join(platform_root, "scripts/*"),
      Path.join(platform_root, "priv/scripts/*")
    ]

    cli_patterns
    |> Enum.flat_map(&Path.wildcard/1)
    |> Enum.filter(&File.regular?/1)
    |> Enum.filter(&is_executable?/1)
    |> length()
  end

  defp count_api_endpoints do
    platform_root = get_platform_root()

    # Find API endpoint definitions
    api_patterns = [
      Path.join(platform_root, "apps/*/lib/**/api/**/*.ex"),
      Path.join(platform_root, "apps/*_api/lib/**/*.ex"),
      Path.join(platform_root, "apps/*/lib/**/controllers/**/*.ex")
    ]

    api_patterns
    |> Enum.flat_map(&Path.wildcard/1)
    |> Enum.flat_map(&extract_api_endpoints/1)
    |> Enum.uniq()
    |> length()
  end

  defp is_valid_mix_task?(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        # Check if file contains Mix.Task behavior
        String.contains?(content, "use Mix.Task") ||
        String.contains?(content, "@behaviour Mix.Task") ||
        String.contains?(content, "defmodule Mix.Tasks.")

      {:error, _} ->
        false
    end
  end

  defp extract_routes_from_file(router_file) do
    case File.read(router_file) do
      {:ok, content} ->
        # Extract Phoenix routes using regex patterns
        route_patterns = [
          ~r/(?:get|post|put|patch|delete|options|head)\s+"([^"]+)"/,
          ~r/(?:get|post|put|patch|delete|options|head)\s+'([^']+)'/,
          ~r/live\s+"([^"]+)"/,
          ~r/live\s+'([^']+)'/,
          ~r/resources\s+"([^"]+)"/,
          ~r/resources\s+'([^']+)'/
        ]

        route_patterns
        |> Enum.flat_map(fn pattern ->
          Regex.scan(pattern, content)
          |> Enum.map(fn [_, route] -> route end)
        end)
        |> Enum.filter(fn route -> not String.starts_with?(route, "_") end)  # Exclude private routes

      {:error, _} ->
        []
    end
  end

  defp extract_api_endpoints(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        # Extract API endpoint definitions
        endpoint_patterns = [
          ~r/def\s+(get|post|put|patch|delete|index|show|create|update|delete)\s*\(/,
          ~r/@doc\s+"(GET|POST|PUT|PATCH|DELETE)\s+([^"]+)"/,
          ~r/plug\s+:([a-z_]+)/
        ]

        endpoint_patterns
        |> Enum.flat_map(fn pattern ->
          Regex.scan(pattern, content)
          |> Enum.map(fn
            [_, action] when is_binary(action) -> action
            [_, method, path] -> "#{method} #{path}"
            _ -> nil
          end)
        end)
        |> Enum.filter(&(&1 != nil))

      {:error, _} ->
        []
    end
  end

  defp is_executable?(file_path) do
    case File.stat(file_path) do
      {:ok, %File.Stat{mode: mode}} ->
        # Check if any execute bit is set
        (mode &&& 0o111) > 0

      {:error, _} ->
        false
    end
  end

  defp calculate_command_breakdown(metrics) do
    total = metrics.total_commands

    if total > 0 do
      %{
        aiad_commands_percent: Float.round(metrics.aiad_commands / total * 100, 1),
        mix_tasks_percent: Float.round(metrics.mix_tasks / total * 100, 1),
        phoenix_routes_percent: Float.round(metrics.phoenix_routes / total * 100, 1),
        cli_commands_percent: Float.round(metrics.cli_commands / total * 100, 1),
        api_endpoints_percent: Float.round(metrics.api_endpoints / total * 100, 1)
      }
    else
      %{}
    end
  end

  defp get_discovery_methods do
    %{
      aiad_file_scan: "Scanning .aiad/commands/ directory for .cmd.md files",
      mix_task_scan: "Analyzing lib/mix/tasks/ for Mix.Task modules",
      router_scan: "Parsing Phoenix router files for route definitions",
      cli_scan: "Checking bin/ and scripts/ directories for executables",
      api_scan: "Analyzing controller files for API endpoints"
    }
  end

  defp validate_command_count(claimed_value, actual_value, command_type) do
    tolerance = calculate_tolerance(claimed_value)

    cond do
      actual_value == claimed_value ->
        {:ok, %{
          status: :exact_match,
          claimed: claimed_value,
          actual: actual_value,
          type: command_type
        }}

      abs(actual_value - claimed_value) <= tolerance ->
        {:ok, %{
          status: :within_tolerance,
          claimed: claimed_value,
          actual: actual_value,
          tolerance: tolerance,
          type: command_type,
          variance: actual_value - claimed_value
        }}

      true ->
        {:error, %{
          status: :significant_difference,
          claimed: claimed_value,
          actual: actual_value,
          tolerance: tolerance,
          type: command_type,
          variance: actual_value - claimed_value,
          variance_percent: Float.round((actual_value - claimed_value) / claimed_value * 100, 1)
        }}
    end
  end

  defp calculate_tolerance(value) when value < 20, do: 2
  defp calculate_tolerance(value) when value < 50, do: 5
  defp calculate_tolerance(value) when value < 200, do: 10
  defp calculate_tolerance(value), do: round(value * 0.05)  # 5% tolerance for large numbers

  defp get_platform_root do
    case Application.get_env(:prismatic, :platform_root) do
      nil -> File.cwd!()
      root -> root
    end
  end
end

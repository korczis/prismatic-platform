defmodule Prismatic.NCLB.MetricCollectors.AgentCollector do
  @moduledoc """
  Collects real-time agent metrics to replace hardcoded agent counts.

  Discovers and counts all types of agents in the platform:
  - AIAD agents from .aiad/agents/
  - Runtime agents from applications
  - Color-team agents
  - Specialized agent types

  Provides evidence validation for agent-related claims.
  """

  require Logger

  alias Prismatic.NCLB.ClaimRegistry.Claim

  @aiad_agents_dir ".aiad/agents"
  @agent_file_patterns ["*.agent.md", "*.aiad.md"]
  @agent_app_patterns ["*_agent*", "*_agents*"]

  def collect do
    start_time = System.monotonic_time(:millisecond)

    metrics = %{
      aiad_agents: count_aiad_agents(),
      runtime_agents: count_runtime_agents(),
      color_team_agents: count_color_team_agents(),
      specialized_agents: count_specialized_agents(),
      agent_apps: count_agent_apps(),
      total_agents: 0,  # Will be calculated
      agent_discovery_methods: get_discovery_methods(),
      collection_metadata: %{
        collected_at: DateTime.utc_now(),
        collection_time_ms: 0  # Will be updated
      }
    }

    # Calculate totals
    total = metrics.aiad_agents + metrics.runtime_agents +
            metrics.color_team_agents + metrics.specialized_agents

    collection_time = System.monotonic_time(:millisecond) - start_time

    %{metrics |
      total_agents: total,
      collection_metadata: %{
        collected_at: DateTime.utc_now(),
        collection_time_ms: collection_time
      }
    }
  end

  def validate_claim(%Claim{type: :agent_count} = claim) do
    current_metrics = collect()

    case claim.id do
      "aiad_agent_count" ->
        validate_agent_count(claim.claimed_value, current_metrics.aiad_agents, "AIAD agents")

      "runtime_agent_count" ->
        validate_agent_count(claim.claimed_value, current_metrics.runtime_agents, "runtime agents")

      "color_team_agent_count" ->
        validate_agent_count(claim.claimed_value, current_metrics.color_team_agents, "color-team agents")

      "total_agent_count" ->
        validate_agent_count(claim.claimed_value, current_metrics.total_agents, "total agents")

      _ ->
        {:error, "Unknown agent count claim: #{claim.id}"}
    end
  end

  def validate_claim(_claim), do: {:error, "Not an agent claim"}

  # Private Functions

  defp count_aiad_agents do
    platform_root = get_platform_root()
    agents_dir = Path.join(platform_root, @aiad_agents_dir)

    if File.dir?(agents_dir) do
      @agent_file_patterns
      |> Enum.flat_map(fn pattern ->
        Path.join(agents_dir, "**/" <> pattern)
        |> Path.wildcard()
      end)
      |> Enum.uniq()
      |> length()
    else
      Logger.warning("AIAD agents directory not found: #{agents_dir}")
      0
    end
  end

  defp count_runtime_agents do
    platform_root = get_platform_root()
    apps_dir = Path.join(platform_root, "apps")

    if File.dir?(apps_dir) do
      # Count GenServers and similar processes that act as agents
      agent_modules = find_agent_modules(apps_dir)
      agent_configs = find_agent_configurations(apps_dir)
      agent_supervisors = find_agent_supervisors(apps_dir)

      # Remove duplicates and count unique runtime agents
      (agent_modules ++ agent_configs ++ agent_supervisors)
      |> Enum.uniq()
      |> length()
    else
      Logger.warning("Apps directory not found: #{apps_dir}")
      0
    end
  end

  defp count_color_team_agents do
    platform_root = get_platform_root()

    # Look for color team specific agents
    color_team_patterns = [
      ".aiad/agents/color-team/**/*.agent.md",
      ".aiad/agents/red-team/**/*.agent.md",
      ".aiad/agents/blue-team/**/*.agent.md",
      ".aiad/agents/white-team/**/*.agent.md",
      ".aiad/agents/purple-team/**/*.agent.md"
    ]

    color_team_patterns
    |> Enum.flat_map(fn pattern ->
      Path.join(platform_root, pattern)
      |> Path.wildcard()
    end)
    |> Enum.uniq()
    |> length()
  end

  defp count_specialized_agents do
    platform_root = get_platform_root()

    # Count specialized agent types (academic, research, etc.)
    specialized_patterns = [
      ".aiad/agents/academic/**/*.agent.md",
      ".aiad/agents/research/**/*.agent.md",
      ".aiad/agents/innovation/**/*.agent.md",
      ".aiad/agents/transcendence/**/*.agent.md"
    ]

    specialized_patterns
    |> Enum.flat_map(fn pattern ->
      Path.join(platform_root, pattern)
      |> Path.wildcard()
    end)
    |> Enum.uniq()
    |> length()
  end

  defp count_agent_apps do
    platform_root = get_platform_root()
    apps_dir = Path.join(platform_root, "apps")

    if File.dir?(apps_dir) do
      @agent_app_patterns
      |> Enum.flat_map(fn pattern ->
        Path.join(apps_dir, pattern)
        |> Path.wildcard()
      end)
      |> Enum.filter(&File.dir?/1)
      |> length()
    else
      0
    end
  end

  defp find_agent_modules(apps_dir) do
    # Find Elixir modules that implement agent behavior
    Path.join(apps_dir, "**/lib/**/*.ex")
    |> Path.wildcard()
    |> Enum.flat_map(&extract_agent_modules/1)
    |> Enum.uniq()
  end

  defp find_agent_configurations(apps_dir) do
    # Find agent configurations in config files
    config_patterns = [
      Path.join(apps_dir, "**/config/**/*.exs"),
      Path.join(apps_dir, "**/priv/**/*.exs")
    ]

    config_patterns
    |> Enum.flat_map(&Path.wildcard/1)
    |> Enum.flat_map(&extract_agent_configs/1)
    |> Enum.uniq()
  end

  defp find_agent_supervisors(apps_dir) do
    # Find supervisors that manage agents
    Path.join(apps_dir, "**/lib/**/*supervisor*.ex")
    |> Path.wildcard()
    |> Enum.filter(&contains_agent_supervision?/1)
  end

  defp extract_agent_modules(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        # Look for modules that implement agent-like behavior
        agent_patterns = [
          ~r/defmodule\s+(\w+(?:\.\w+)*Agent)/,
          ~r/defmodule\s+(\w+(?:\.\w+)*)\s+do[^}]*use\s+Agent/,
          ~r/defmodule\s+(\w+(?:\.\w+)*)\s+do[^}]*use\s+GenServer[^}]*@behaviour.*Agent/,
          ~r/defmodule\s+(\w+(?:\.\w+)*)\s+do[^}]*@agent\s+true/
        ]

        agent_patterns
        |> Enum.flat_map(fn pattern ->
          Regex.scan(pattern, content)
          |> Enum.map(fn [_, module_name] -> module_name end)
        end)

      {:error, _} ->
        []
    end
  end

  defp extract_agent_configs(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        # Look for agent configuration entries
        config_patterns = [
          ~r/config\s+:(\w+_agent\w*)/,
          ~r/config\s+:(\w+)\s*,\s*agent:/,
          ~r/(\w+_agent\w*)\s*:/
        ]

        config_patterns
        |> Enum.flat_map(fn pattern ->
          Regex.scan(pattern, content)
          |> Enum.map(fn [_, config_name] -> config_name end)
        end)

      {:error, _} ->
        []
    end
  end

  defp contains_agent_supervision?(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        agent_supervision_patterns = [
          ~r/\{\w*[Aa]gent\w*,/,
          ~r/worker\(\w*[Aa]gent\w*,/,
          ~r/supervisor\(\w*[Aa]gent\w*/
        ]

        Enum.any?(agent_supervision_patterns, fn pattern ->
          Regex.match?(pattern, content)
        end)

      {:error, _} ->
        false
    end
  end

  defp get_discovery_methods do
    %{
      aiad_file_scan: "Scanning .aiad/agents/ directory for .agent.md files",
      runtime_module_scan: "Analyzing Elixir modules for agent patterns",
      config_scan: "Scanning configuration files for agent definitions",
      supervisor_scan: "Analyzing supervision trees for agent workers",
      app_name_scan: "Checking app names for agent-related patterns"
    }
  end

  defp validate_agent_count(claimed_value, actual_value, agent_type) do
    tolerance = calculate_tolerance(claimed_value)

    cond do
      actual_value == claimed_value ->
        {:ok, %{
          status: :exact_match,
          claimed: claimed_value,
          actual: actual_value,
          type: agent_type
        }}

      abs(actual_value - claimed_value) <= tolerance ->
        {:ok, %{
          status: :within_tolerance,
          claimed: claimed_value,
          actual: actual_value,
          tolerance: tolerance,
          type: agent_type,
          variance: actual_value - claimed_value
        }}

      true ->
        {:error, %{
          status: :significant_difference,
          claimed: claimed_value,
          actual: actual_value,
          tolerance: tolerance,
          type: agent_type,
          variance: actual_value - claimed_value,
          variance_percent: Float.round((actual_value - claimed_value) / claimed_value * 100, 1)
        }}
    end
  end

  defp calculate_tolerance(value) when value < 50, do: 5
  defp calculate_tolerance(value) when value < 200, do: 10
  defp calculate_tolerance(value) when value < 1000, do: 25
  defp calculate_tolerance(value), do: round(value * 0.05)  # 5% tolerance for large numbers

  defp get_platform_root do
    # Try to determine the platform root directory
    case Application.get_env(:prismatic, :platform_root) do
      nil ->
        # Fall back to current working directory assumption
        File.cwd!()

      root ->
        root
    end
  end
end

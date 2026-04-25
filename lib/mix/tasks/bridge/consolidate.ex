defmodule Mix.Tasks.Bridge.Consolidate do
  @moduledoc """
  Consolidate 4 separate registries into unified master registry.

  Eliminates duplication between:
  - .aiad/cross-references.json (191 refs)
  - .claude/aiad-trinity-bridge-index.json (539 agents)
  - .claude/config/complete-agent-registry.json (42 agents)
  - .zed/agents/registry.json (233 agents)

  Creates single source of truth with live data.
  """

  use Mix.Task
  require Logger

  @shortdoc "Consolidate multiple registries into unified master registry"

  @registry_files [
    ".aiad/cross-references.json",
    ".claude/aiad-trinity-bridge-index.json",
    ".claude/config/complete-agent-registry.json",
    ".zed/agents/registry.json"
  ]

  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [dry_run: :boolean])

    Mix.shell().info("🔄 Consolidating Registry Files...")
    Mix.shell().info("")

    # Analyze existing registries
    analyze_existing_registries()

    # Generate unified master registry
    master_registry = generate_master_registry()

    # Show consolidation results
    show_consolidation_results(master_registry)

    # Write master registry unless dry run
    unless opts[:dry_run] do
      write_master_registry(master_registry)
      Mix.shell().info("✅ Master registry written to .aiad/master-registry.json")
    else
      Mix.shell().info("📄 Dry run - no files written")
    end
  end

  defp analyze_existing_registries do
    Mix.shell().info("📊 Current Registry Analysis:")

    Enum.each(@registry_files, fn file ->
      if File.exists?(file) do
        case Jason.decode(File.read!(file)) do
          {:ok, data} ->
            size = analyze_registry_size(data)
            Mix.shell().info("  ✅ #{file}: #{size}")
          {:error, _} ->
            Mix.shell().info("  ❌ #{file}: Invalid JSON")
        end
      else
        Mix.shell().info("  ⚠️  #{file}: Not found")
      end
    end)

    Mix.shell().info("")
  end

  defp analyze_registry_size(data) when is_map(data) do
    cond do
      Map.has_key?(data, "agents") and Map.has_key?(data, "commands") ->
        "#{length(data["agents"])} agents, #{length(data["commands"])} commands"
      Map.has_key?(data, "agents") ->
        "#{length(data["agents"])} agents"
      is_list(data) ->
        "#{length(data)} entries"
      true ->
        "#{map_size(data)} entries"
    end
  end

  defp analyze_registry_size(data) when is_list(data), do: "#{length(data)} entries"
  defp analyze_registry_size(_), do: "unknown structure"

  defp generate_master_registry do
    # Scan live file system as source of truth
    agents = scan_live_agents()
    commands = scan_live_commands()

    # Build unified registry
    %{
      "version" => "1.0.0",
      "generated_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "source" => "live_filesystem_scan",
      "agents" => %{
        "total" => length(agents),
        "by_domain" => group_by_domain(agents),
        "entries" => agents
      },
      "commands" => %{
        "total" => length(commands),
        "by_category" => group_by_category(commands),
        "entries" => commands
      },
      "cross_references" => generate_cross_references(agents, commands),
      "statistics" => %{
        "agents_total" => length(agents),
        "commands_total" => length(commands),
        "domains" => count_domains(agents),
        "categories" => count_categories(commands)
      }
    }
  end

  defp scan_live_agents do
    Path.wildcard(".aiad/agents/*.agent.md")
    |> Enum.map(&extract_agent_metadata/1)
    |> Enum.reject(&is_nil/1)
  end

  defp scan_live_commands do
    Path.wildcard(".aiad/commands/*.cmd.md")
    |> Enum.map(&extract_command_metadata/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_agent_metadata(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path, ".agent.md")

      %{
        "name" => name,
        "file_path" => file_path,
        "domain" => extract_domain(content),
        "authority_level" => extract_authority(content),
        "last_modified" => File.stat!(file_path).mtime |> DateTime.from_naive!(0) |> DateTime.to_iso8601(),
        "symlink_target" => check_symlink_target(name)
      }
    rescue
      error ->
        Logger.warning("Failed to extract agent metadata from #{file_path}: #{inspect(error)}")
        nil
    end
  end

  defp extract_command_metadata(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path, ".cmd.md")

      %{
        "name" => name,
        "file_path" => file_path,
        "category" => extract_category(content),
        "last_modified" => File.stat!(file_path).mtime |> DateTime.from_naive!(0) |> DateTime.to_iso8601()
      }
    rescue
      error ->
        Logger.warning("Failed to extract command metadata from #{file_path}: #{inspect(error)}")
        nil
    end
  end

  defp extract_domain(content) do
    cond do
      String.contains?(content, "intelligence") or String.contains?(content, "osint") -> "intelligence"
      String.contains?(content, "security") or String.contains?(content, "color-team") -> "security"
      String.contains?(content, "development") or String.contains?(content, "code") -> "development"
      String.contains?(content, "infrastructure") or String.contains?(content, "deploy") -> "infrastructure"
      String.contains?(content, "quality") or String.contains?(content, "test") -> "quality"
      String.contains?(content, "evolution") or String.contains?(content, "archer") -> "evolution"
      true -> "general"
    end
  end

  defp extract_authority(content) do
    case Regex.run(~r/authority.*level.*:.*(\w+)/i, content) do
      [_, level] -> level |> String.downcase()
      nil -> "standard"
    end
  end

  defp extract_category(content) do
    cond do
      String.contains?(content, "archer") -> "archer"
      String.contains?(content, "security") -> "security"
      String.contains?(content, "quality") -> "quality"
      String.contains?(content, "development") -> "development"
      true -> "general"
    end
  end

  defp check_symlink_target(agent_name) do
    claude_path = ".claude/agents/#{agent_name}.md"
    if File.exists?(claude_path) do
      case File.read_link(claude_path) do
        {:ok, target} -> target
        {:error, _} -> nil
      end
    else
      nil
    end
  end

  defp group_by_domain(agents) do
    agents
    |> Enum.group_by(& &1["domain"])
    |> Map.new(fn {domain, agents} -> {domain, length(agents)} end)
  end

  defp group_by_category(commands) do
    commands
    |> Enum.group_by(& &1["category"])
    |> Map.new(fn {category, commands} -> {category, length(commands)} end)
  end

  defp count_domains(agents), do: agents |> Enum.map(& &1["domain"]) |> Enum.uniq() |> length()
  defp count_categories(commands), do: commands |> Enum.map(& &1["category"]) |> Enum.uniq() |> length()

  defp generate_cross_references(agents, commands) do
    agent_names = MapSet.new(agents, & &1["name"])
    command_names = MapSet.new(commands, & &1["name"])

    %{
      "command_to_agent_matches" => find_name_matches(command_names, agent_names),
      "potential_orphans" => find_orphans(command_names, agent_names)
    }
  end

  defp find_name_matches(command_names, agent_names) do
    Enum.filter(command_names, &MapSet.member?(agent_names, &1))
  end

  defp find_orphans(command_names, agent_names) do
    MapSet.difference(command_names, agent_names) |> MapSet.to_list()
  end

  defp show_consolidation_results(master_registry) do
    Mix.shell().info("📊 Consolidation Results:")
    Mix.shell().info("  Agents: #{master_registry["agents"]["total"]}")
    Mix.shell().info("  Commands: #{master_registry["commands"]["total"]}")
    Mix.shell().info("  Domains: #{length(Map.keys(master_registry["agents"]["by_domain"]))}")
    Mix.shell().info("  Categories: #{length(Map.keys(master_registry["commands"]["by_category"]))}")

    cross_refs = master_registry["cross_references"]
    Mix.shell().info("  Command-Agent Matches: #{length(cross_refs["command_to_agent_matches"])}")
    Mix.shell().info("  Potential Orphans: #{length(cross_refs["potential_orphans"])}")
    Mix.shell().info("")
  end

  defp write_master_registry(master_registry) do
    content = Jason.encode!(master_registry, pretty: true)
    File.write!(".aiad/master-registry.json", content)
  end
end

#!/usr/bin/env elixir

# Agent Migration Tool
# Converts agent documentation from AGENT_REGISTRY.md to .agent.md format
#
# Usage:
#   elixir .aiad/tools/migrate-agent.exs <agent-name>
#   elixir .aiad/tools/migrate-agent.exs supreme-commander
#
# Options:
#   --dry-run    Show what would be created without writing files
#   --force      Overwrite existing agent files
#   --all        Migrate all agents from registry

defmodule AgentMigrator do
  @moduledoc """
  Migrates agent documentation from AGENT_REGISTRY.md to AIAD .agent.md format.

  Extracts:
  - Agent name and description
  - Capabilities and roles
  - Domain expertise
  - Tools and dependencies
  - Usage examples

  Generates:
  - Properly formatted .agent.md file
  - Machine-readable agent-spec YAML block
  - Comprehensive documentation
  """

  @agent_registry_path ".claude/AGENT_REGISTRY.md"
  @aiad_agents_dir ".aiad/agents"

  def main(args) do
    {opts, args, _} = OptionParser.parse(args,
      switches: [dry_run: :boolean, force: :boolean, all: :boolean],
      aliases: [d: :dry_run, f: :force, a: :all]
    )

    cond do
      opts[:all] ->
        migrate_all_agents(opts)

      length(args) == 0 ->
        print_usage()
        System.halt(1)

      true ->
        agent_name = List.first(args)
        migrate_agent(agent_name, opts)
    end
  end

  defp migrate_agent(agent_name, opts) do
    IO.puts("\n🔄 Migrating agent: #{agent_name}")

    # Load agent registry
    case File.read(@agent_registry_path) do
      {:ok, registry_content} ->
        case extract_agent_info(registry_content, agent_name) do
          {:ok, agent_info} ->
            generate_agent_file(agent_info, opts)

          {:error, :not_found} ->
            IO.puts("❌ Agent '#{agent_name}' not found in AGENT_REGISTRY.md")
            IO.puts("\n💡 Tip: Use --all to see all available agents")
            System.halt(1)
        end

      {:error, reason} ->
        IO.puts("❌ Failed to read #{@agent_registry_path}: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp migrate_all_agents(opts) do
    IO.puts("\n🔄 Migrating all agents from AGENT_REGISTRY.md")

    case File.read(@agent_registry_path) do
      {:ok, registry_content} ->
        agents = list_all_agents(registry_content)

        IO.puts("\n📋 Found #{length(agents)} agents:")
        Enum.each(agents, fn name -> IO.puts("   - #{name}") end)

        if opts[:dry_run] do
          IO.puts("\n✅ Dry run complete - no files written")
        else
          IO.puts("\n⚙️  Starting migration...")

          results = Enum.map(agents, fn agent_name ->
            case extract_agent_info(registry_content, agent_name) do
              {:ok, agent_info} ->
                generate_agent_file(agent_info, opts)
                {:ok, agent_name}

              {:error, reason} ->
                {:error, agent_name, reason}
            end
          end)

          successes = Enum.count(results, &match?({:ok, _}, &1))
          failures = Enum.count(results, &match?({:error, _, _}, &1))

          IO.puts("\n✅ Migration complete:")
          IO.puts("   - Successful: #{successes}")
          IO.puts("   - Failed: #{failures}")
        end

      {:error, reason} ->
        IO.puts("❌ Failed to read #{@agent_registry_path}: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp extract_agent_info(registry_content, agent_name) do
    # Parse agent registry markdown to extract agent information
    # This is a simplified version - production would use more robust parsing

    # Look for agent section headers (e.g., "### agent-name")
    agent_pattern = ~r/###\s+`?#{Regex.escape(agent_name)}`?\s*\n(.*?)(?=\n###|\z)/s

    case Regex.run(agent_pattern, registry_content, capture: :all) do
      [_full_match, content] ->
        parse_agent_section(agent_name, content)

      nil ->
        {:error, :not_found}
    end
  end

  defp parse_agent_section(agent_name, content) do
    # Extract key information from agent section
    info = %{
      id: agent_name,
      name: format_agent_name(agent_name),
      description: extract_description(content),
      domain: extract_domain(content),
      capabilities: extract_capabilities(content),
      roles: extract_roles(content),
      tools: extract_tools(content),
      priority: extract_priority(content),
      examples: extract_examples(content)
    }

    {:ok, info}
  end

  defp format_agent_name(agent_id) do
    agent_id
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp extract_description(content) do
    # Extract first paragraph as description
    case Regex.run(~r/\*\*Description\*\*:\s*(.+?)(?:\n\n|\n\*\*)/s, content) do
      [_, desc] -> String.trim(desc)
      nil ->
        # Fallback: take first non-header line
        content
        |> String.split("\n")
        |> Enum.find("", fn line ->
          line = String.trim(line)
          line != "" and not String.starts_with?(line, "#") and not String.starts_with?(line, "**")
        end)
        |> String.trim()
    end
  end

  defp extract_domain(content) do
    case Regex.run(~r/\*\*Domain\*\*:\s*(.+?)(?:\n|$)/s, content) do
      [_, domain] -> String.trim(domain)
      nil -> "general"
    end
  end

  defp extract_capabilities(content) do
    case Regex.run(~r/\*\*Capabilities\*\*:\s*\n((?:[-*]\s+.+?\n)+)/s, content) do
      [_, caps_text] ->
        caps_text
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.starts_with?(&1, "-") or String.starts_with?(&1, "*")))
        |> Enum.map(fn line ->
          line
          |> String.trim_leading("-")
          |> String.trim_leading("*")
          |> String.trim()
          |> String.downcase()
          |> String.replace(~r/[^a-z0-9\s-]/, "")
          |> String.replace(~r/\s+/, "-")
        end)
        |> Enum.reject(&(&1 == ""))

      nil -> ["strategic-thinking", "problem-solving"]
    end
  end

  defp extract_roles(content) do
    case Regex.run(~r/\*\*Roles?\*\*:\s*\n((?:[-*]\s+.+?\n)+)/s, content) do
      [_, roles_text] ->
        roles_text
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.starts_with?(&1, "-") or String.starts_with?(&1, "*")))
        |> Enum.map(fn line ->
          line
          |> String.trim_leading("-")
          |> String.trim_leading("*")
          |> String.trim()
        end)
        |> Enum.reject(&(&1 == ""))

      nil -> ["agent", "specialist"]
    end
  end

  defp extract_tools(content) do
    case Regex.run(~r/\*\*Tools?\*\*:\s*\n((?:[-*]\s+.+?\n)+)/s, content) do
      [_, tools_text] ->
        tools_text
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.starts_with?(&1, "-") or String.starts_with?(&1, "*")))
        |> Enum.map(fn line ->
          line
          |> String.trim_leading("-")
          |> String.trim_leading("*")
          |> String.trim()
          |> String.downcase()
        end)
        |> Enum.reject(&(&1 == ""))

      nil -> ["read", "write", "edit", "bash"]
    end
  end

  defp extract_priority(content) do
    cond do
      String.contains?(content, "P0") or String.contains?(content, "Critical") -> "critical"
      String.contains?(content, "P1") or String.contains?(content, "High") -> "high"
      String.contains?(content, "P2") or String.contains?(content, "Medium") -> "medium"
      true -> "normal"
    end
  end

  defp extract_examples(content) do
    case Regex.run(~r/\*\*Examples?\*\*:\s*\n((?:[-*]\s+.+?\n)+)/s, content) do
      [_, examples_text] ->
        examples_text
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.starts_with?(&1, "-") or String.starts_with?(&1, "*")))
        |> Enum.map(fn line ->
          line
          |> String.trim_leading("-")
          |> String.trim_leading("*")
          |> String.trim()
        end)
        |> Enum.reject(&(&1 == ""))

      nil -> []
    end
  end

  defp generate_agent_file(agent_info, opts) do
    output_path = Path.join(@aiad_agents_dir, "#{agent_info.id}.agent.md")

    # Check if file exists
    if File.exists?(output_path) and not opts[:force] do
      IO.puts("⚠️  File already exists: #{output_path}")
      IO.puts("   Use --force to overwrite")
      {:error, :exists}
    else
      content = generate_agent_markdown(agent_info)

      if opts[:dry_run] do
        IO.puts("\n📄 Would create: #{output_path}")
        IO.puts("   Size: #{byte_size(content)} bytes")
        {:ok, :dry_run}
      else
        case File.write(output_path, content) do
          :ok ->
            IO.puts("✅ Created: #{output_path}")
            {:ok, output_path}

          {:error, reason} ->
            IO.puts("❌ Failed to write #{output_path}: #{inspect(reason)}")
            {:error, reason}
        end
      end
    end
  end

  defp generate_agent_markdown(info) do
    """
    # #{info.name}

    **Agent Type**: Specialized Domain Expert
    **Domain**: #{info.domain}
    **Authority Level**: Domain Expertise - Specialized knowledge with tactical autonomy

    ## Purpose

    #{info.description}

    ## Capabilities

    #{Enum.map_join(info.capabilities, "\n", fn cap -> "- #{format_capability(cap)}" end)}

    ## Agent Specification

    ```agent-spec yaml
    agent-spec:
      name: #{info.id}
      version: 1.0.0
      type: domain-expert
      domain: #{info.domain}

      capabilities:
    #{Enum.map_join(info.capabilities, "\n", fn cap -> "    - #{cap}" end)}

      roles:
    #{Enum.map_join(info.roles, "\n", fn role -> "    - #{role}" end)}

      tools:
    #{Enum.map_join(info.tools, "\n", fn tool -> "    - #{tool}" end)}

      priority: #{info.priority}

      metadata:
        generated_by: aiad-migrator
        generated_at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
        source: .claude/AGENT_REGISTRY.md
    ```

    ## Roles

    #{Enum.map_join(info.roles, "\n", fn role -> "- **#{role}**" end)}

    ## Tools Available

    #{Enum.map_join(info.tools, "\n", fn tool -> "- #{String.capitalize(tool)}" end)}

    #{if length(info.examples) > 0 do
      """
      ## Usage Examples

      #{Enum.map_join(info.examples, "\n\n", fn example -> "**Example**: #{example}" end)}
      """
    else
      ""
    end}

    ## Integration

    This agent integrates with:
    - AIAD ecosystem via manifest.toml
    - Claude Code via agent registry
    - MCP servers for enhanced capabilities
    - Platform telemetry and monitoring

    ## Quality Standards

    - Response time: < 2 seconds for simple queries
    - Accuracy: > 95% for domain-specific tasks
    - Test coverage: > 90% for all agent logic
    - Documentation: Comprehensive with examples

    ---

    **Generated by**: AIAD Migration Tool
    **Last Updated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    """
  end

  defp format_capability(cap) do
    cap
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp list_all_agents(registry_content) do
    # Extract all agent names from registry
    Regex.scan(~r/###\s+`?([a-z0-9-]+)`?\s*\n/, registry_content)
    |> Enum.map(fn [_, name] -> name end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp print_usage do
    IO.puts("""

    🔧 AIAD Agent Migration Tool

    Convert agent documentation from AGENT_REGISTRY.md to AIAD .agent.md format

    Usage:
      elixir .aiad/tools/migrate-agent.exs <agent-name> [options]
      elixir .aiad/tools/migrate-agent.exs --all [options]

    Options:
      --dry-run, -d    Show what would be created without writing files
      --force, -f      Overwrite existing agent files
      --all, -a        Migrate all agents from registry

    Examples:
      # Migrate single agent
      elixir .aiad/tools/migrate-agent.exs supreme-commander

      # Dry run for single agent
      elixir .aiad/tools/migrate-agent.exs archer-supreme --dry-run

      # Migrate all agents
      elixir .aiad/tools/migrate-agent.exs --all

      # Force overwrite all agents
      elixir .aiad/tools/migrate-agent.exs --all --force

    Output:
      Creates .agent.md files in .aiad/agents/ directory

    """)
  end
end

# Run the migrator
AgentMigrator.main(System.argv())

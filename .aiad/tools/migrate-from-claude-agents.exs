#!/usr/bin/env elixir

# Strategic Agent Migration Tool - Wave 1
# Converts existing .claude/agents/*.md files to AIAD .agent.md format
#
# Usage:
#   elixir .aiad/tools/migrate-from-claude-agents.exs <agent-file-path>
#   elixir .aiad/tools/migrate-from-claude-agents.exs .claude/agents/commandos/archer-supreme.md
#
# Options:
#   --dry-run    Show what would be created without writing files
#   --force      Overwrite existing agent files

defmodule StrategicAgentMigrator do
  @moduledoc """
  Migrates high-quality agent documentation from .claude/agents/ to AIAD format.

  Preserves rich metadata from YAML frontmatter and converts to AIAD spec format.
  """

  @aiad_agents_dir ".aiad/agents"

  def main(args) do
    {opts, args, _} = OptionParser.parse(args,
      switches: [dry_run: :boolean, force: :boolean],
      aliases: [d: :dry_run, f: :force]
    )

    case args do
      [] ->
        print_usage()
        System.halt(1)

      [agent_file_path] ->
        migrate_agent_file(agent_file_path, opts)

      _ ->
        IO.puts("❌ Error: Too many arguments")
        print_usage()
        System.halt(1)
    end
  end

  defp migrate_agent_file(source_path, opts) do
    IO.puts("\n🔄 Migrating agent from: #{source_path}")

    case File.read(source_path) do
      {:ok, content} ->
        case parse_agent_file(content, source_path) do
          {:ok, agent_spec} ->
            generate_aiad_agent(agent_spec, opts)

          {:error, reason} ->
            IO.puts("❌ Failed to parse agent file: #{inspect(reason)}")
            System.halt(1)
        end

      {:error, reason} ->
        IO.puts("❌ Failed to read #{source_path}: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp parse_agent_file(content, source_path) do
    # Extract YAML frontmatter
    case Regex.run(~r/^---\n(.+?)\n---/s, content) do
      [_, frontmatter] ->
        # Parse the frontmatter and main content
        main_content = String.replace(content, ~r/^---\n.+?\n---\n/s, "")

        agent_spec = %{
          id: extract_agent_id(frontmatter),
          name: extract_field(frontmatter, "name"),
          description: extract_field(frontmatter, "description"),
          version: extract_field(frontmatter, "version", "1.0.0"),
          agent_type: extract_field(frontmatter, "agent_type", "specialist"),
          hierarchy_level: extract_field(frontmatter, "hierarchy_level", "L2"),
          command_authority: extract_field(frontmatter, "command_authority", "Domain Expertise"),
          primary_domains: extract_list_field(frontmatter, "primary_domains"),
          knowledge_areas: extract_list_field(frontmatter, "knowledge_areas"),
          tools: extract_field(frontmatter, "tools", "Read, Write, Edit, Bash, Grep, Glob"),
          model: extract_field(frontmatter, "model", "sonnet"),
          status: extract_field(frontmatter, "status", "active"),
          coordinates_with: extract_list_field(frontmatter, "coordinates_with"),
          reports_to: extract_field(frontmatter, "reports_to"),
          main_content: main_content,
          source_path: source_path
        }

        {:ok, agent_spec}

      nil ->
        {:error, :no_frontmatter}
    end
  end

  defp extract_agent_id(frontmatter) do
    case extract_field(frontmatter, "agent_id") do
      "" -> extract_field(frontmatter, "name", "unknown-agent")
      id -> id
    end
  end

  defp extract_field(frontmatter, field_name, default \\ "") do
    pattern = ~r/^#{field_name}:\s*(.+?)$/m

    case Regex.run(pattern, frontmatter) do
      [_, value] -> String.trim(value)
      nil -> default
    end
  end

  defp extract_list_field(frontmatter, field_name) do
    # Match YAML list format:
    # field_name:
    #   - item1
    #   - item2
    pattern = ~r/^#{field_name}:\s*\n((?:\s+- .+\n?)+)/m

    case Regex.run(pattern, frontmatter) do
      [_, list_content] ->
        list_content
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.starts_with?(&1, "-"))
        |> Enum.map(fn line ->
          line
          |> String.trim_leading("-")
          |> String.trim()
        end)
        |> Enum.reject(&(&1 == ""))

      nil -> []
    end
  end

  defp generate_aiad_agent(spec, opts) do
    output_filename = "#{spec.id}.agent.md"
    output_path = Path.join(@aiad_agents_dir, output_filename)

    # Check if file exists
    if File.exists?(output_path) and not opts[:force] do
      IO.puts("⚠️  File already exists: #{output_path}")
      IO.puts("   Use --force to overwrite")
      {:error, :exists}
    else
      content = generate_aiad_markdown(spec)

      if opts[:dry_run] do
        IO.puts("\n📄 Would create: #{output_path}")
        IO.puts("   Size: #{byte_size(content)} bytes")
        IO.puts("\n--- Preview (first 50 lines) ---")
        content
        |> String.split("\n")
        |> Enum.take(50)
        |> Enum.each(&IO.puts/1)
        IO.puts("--- End preview ---\n")
        {:ok, :dry_run}
      else
        case File.write(output_path, content) do
          :ok ->
            IO.puts("✅ Created: #{output_path}")
            validate_aiad_agent(output_path)
            {:ok, output_path}

          {:error, reason} ->
            IO.puts("❌ Failed to write #{output_path}: #{inspect(reason)}")
            {:error, reason}
        end
      end
    end
  end

  defp generate_aiad_markdown(spec) do
    tools_list = String.split(spec.tools, ",") |> Enum.map(&String.trim/1) |> Enum.join(", ")

    """
    # #{spec.name}

    **Agent ID**: `#{spec.id}`
    **Version**: #{spec.version}
    **Type**: #{spec.agent_type}
    **Hierarchy Level**: #{spec.hierarchy_level}
    **Status**: #{spec.status}

    ## Purpose

    #{spec.description}

    ## Agent Specification

    ```agent-spec yaml
    agent-spec:
      id: "#{spec.id}"
      version: "#{spec.version}"
      name: "#{spec.name}"
      type: "#{spec.agent_type}"

      hierarchy:
        level: "#{spec.hierarchy_level}"
        authority: "#{spec.command_authority}"
        reports_to: "#{spec.reports_to}"

      domains:
    #{format_list(spec.primary_domains, "    ")}

      knowledge:
    #{format_list(spec.knowledge_areas, "    ")}

      capabilities:
        tools: [#{tools_list}]
        model: "#{spec.model}"

      coordination:
        coordinates_with:
    #{format_list(spec.coordinates_with, "      ")}

      metadata:
        source: "#{spec.source_path}"
        migrated_at: "#{DateTime.utc_now() |> DateTime.to_iso8601()}"
        migration_tool: "strategic-agent-migrator"
        aiad_version: "1.0.0"
    ```

    ## Command Authority

    **Level**: #{spec.command_authority}

    #{if spec.hierarchy_level == "L0" do
      "**Supreme Authority**: Platform-wide strategic and tactical command"
    else
      if spec.hierarchy_level == "L1" do
        "**Tactical Authority**: Unlimited authority for impossible missions"
      else
        "**Domain Authority**: Specialized expertise with tactical autonomy"
      end
    end}

    ## Primary Domains

    #{format_bullets(spec.primary_domains)}

    ## Knowledge Areas

    #{format_bullets(spec.knowledge_areas)}

    ## Coordination

    #{if spec.reports_to != "" do
      "**Reports to**: `#{spec.reports_to}`\n"
    else
      ""
    end}#{if length(spec.coordinates_with) > 0 do
      "**Coordinates with**:\n#{format_bullets(spec.coordinates_with)}"
    else
      "*Independent agent - no direct coordination requirements*"
    end}

    ## Original Documentation

    #{spec.main_content}

    ---

    **Migration Information**:
    - **Source**: #{spec.source_path}
    - **Migrated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    - **Tool**: Strategic Agent Migrator (Wave 1)
    - **AIAD Version**: 1.0.0
    """
  end

  defp format_list(items, indent) when is_list(items) and length(items) > 0 do
    items
    |> Enum.map(fn item -> "#{indent}- \"#{item}\"" end)
    |> Enum.join("\n")
  end
  defp format_list(_, _), do: "    - \"general\""

  defp format_bullets(items) when is_list(items) and length(items) > 0 do
    items
    |> Enum.map(fn item -> "- #{item}" end)
    |> Enum.join("\n")
  end
  defp format_bullets(_), do: "*No specific domains defined*"

  defp validate_aiad_agent(agent_path) do
    IO.puts("\n🔍 Validating AIAD agent...")

    # Run AIAD indexer to validate
    case System.cmd("./.aiad/bin/aiad", ["index"], stderr_to_stdout: true) do
      {output, 0} ->
        if String.contains?(output, "✓ Indexed") do
          IO.puts("✅ AIAD validation passed")
        else
          IO.puts("⚠️  AIAD indexer completed but check output:")
          IO.puts(output)
        end

      {output, _} ->
        IO.puts("⚠️  AIAD validation warning:")
        IO.puts(output)
    end
  end

  defp print_usage do
    IO.puts("""

    🏹 Strategic Agent Migrator - ARCHER SUPREME Wave 1

    Convert high-quality agent documentation from .claude/agents/ to AIAD format

    Usage:
      elixir .aiad/tools/migrate-from-claude-agents.exs <agent-file-path> [options]

    Options:
      --dry-run, -d    Show what would be created without writing files
      --force, -f      Overwrite existing agent files

    Examples:
      # Migrate ARCHER SUPREME
      elixir .aiad/tools/migrate-from-claude-agents.exs .claude/agents/commandos/archer-supreme.md

      # Dry run for Supreme Commander
      elixir .aiad/tools/migrate-from-claude-agents.exs .claude/agents/meta/supreme-commander.md --dry-run

      # Force overwrite
      elixir .aiad/tools/migrate-from-claude-agents.exs .claude/agents/meta/strategic-command.md --force

    Wave 1 Target Agents:
      1. supreme-commander          (.claude/agents/meta/supreme-commander.md)
      2. archer-supreme             (.claude/agents/commandos/archer-supreme.md)
      3. strategic-command          (.claude/agents/meta/strategic-command.md)
      4. tactical-command           (.claude/agents/meta/tactical-command.md)
      5. supreme-coordinator        (.claude/agents/meta/supreme-coordinator.md)
      6. unified-orchestrator       (TBD - may need to create)

    Output:
      Creates .agent.md files in .aiad/agents/ directory with full AIAD compliance

    """)
  end
end

# Run the migrator
StrategicAgentMigrator.main(System.argv())

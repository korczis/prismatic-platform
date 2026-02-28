#!/usr/bin/env elixir

# Strategic Command Migration Tool - Wave 1
# Converts existing .claude/commands/*.md files to AIAD .cmd.md format
#
# Usage:
#   elixir .aiad/tools/migrate-from-claude-commands.exs <command-file-path>
#   elixir .aiad/tools/migrate-from-claude-commands.exs .claude/commands/archer-supreme.md
#
# Options:
#   --dry-run    Show what would be created without writing files
#   --force      Overwrite existing command files

defmodule StrategicCommandMigrator do
  @moduledoc """
  Migrates command documentation from .claude/commands/ to AIAD format.

  Preserves metadata from YAML frontmatter and converts to AIAD command spec.
  """

  @aiad_commands_dir ".aiad/commands"

  def main(args) do
    {opts, args, _} = OptionParser.parse(args,
      switches: [dry_run: :boolean, force: :boolean],
      aliases: [d: :dry_run, f: :force]
    )

    case args do
      [] ->
        print_usage()
        System.halt(1)

      [command_file_path] ->
        migrate_command_file(command_file_path, opts)

      _ ->
        IO.puts("❌ Error: Too many arguments")
        print_usage()
        System.halt(1)
    end
  end

  defp migrate_command_file(source_path, opts) do
    IO.puts("\n🔄 Migrating command from: #{source_path}")

    case File.read(source_path) do
      {:ok, content} ->
        command_name = Path.basename(source_path, ".md")

        case parse_command_file(content, source_path, command_name) do
          {:ok, command_spec} ->
            generate_aiad_command(command_spec, opts)

          {:error, reason} ->
            IO.puts("❌ Failed to parse command file: #{inspect(reason)}")
            System.halt(1)
        end

      {:error, reason} ->
        IO.puts("❌ Failed to read #{source_path}: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp parse_command_file(content, source_path, command_name) do
    # Extract YAML frontmatter
    case Regex.run(~r/^---\n(.+?)\n---/s, content) do
      [_, frontmatter] ->
        # Parse the frontmatter and main content
        main_content = String.replace(content, ~r/^---\n.+?\n---\n/s, "")

        # Infer agent from command name or content
        agent_id = infer_agent(command_name, content)

        command_spec = %{
          id: command_name,
          name: "/#{command_name}",
          description: extract_field(frontmatter, "description", "Command description"),
          agent: agent_id,
          model: extract_field(frontmatter, "model", "sonnet"),
          tools: extract_field(frontmatter, "allowed-tools", "Read, Write, Edit, Bash, Grep, Glob"),
          argument_hint: extract_field(frontmatter, "argument-hint", ""),
          category: infer_category(command_name, content),
          priority: infer_priority(content),
          parameters: extract_parameters(main_content),
          examples: extract_examples(main_content),
          main_content: main_content,
          source_path: source_path
        }

        {:ok, command_spec}

      nil ->
        {:error, :no_frontmatter}
    end
  end

  defp extract_field(frontmatter, field_name, default \\ "") do
    pattern = ~r/^#{field_name}:\s*(.+?)$/m

    case Regex.run(pattern, frontmatter) do
      [_, value] -> String.trim(value)
      nil -> default
    end
  end

  defp infer_agent(command_name, content) do
    cond do
      command_name in ["archer-supreme", "emergency"] -> "archer-supreme"
      command_name == "orchestrate" -> "unified-orchestrator"
      command_name in ["focus", "operation-order"] -> "strategic-command"
      command_name in ["brainstorm", "ask"] -> "strategic-command"
      command_name == "review" -> "supreme-coordinator"
      String.contains?(content, "ARCHER") -> "archer-supreme"
      String.contains?(content, "Supreme Command") -> "supreme-commander"
      String.contains?(content, "Strategic") -> "strategic-command"
      String.contains?(content, "Tactical") -> "tactical-command"
      true -> "unknown"
    end
  end

  defp infer_category(command_name, content) do
    cond do
      command_name in ["archer-supreme", "emergency"] -> "crisis-management"
      command_name == "orchestrate" -> "orchestration"
      command_name in ["focus", "operation-order"] -> "strategic-planning"
      command_name in ["brainstorm", "ask", "review"] -> "collaboration"
      String.contains?(content, "OSINT") -> "intelligence"
      String.contains?(content, "deploy") -> "deployment"
      true -> "general"
    end
  end

  defp infer_priority(content) do
    cond do
      String.contains?(content, "P0") or String.contains?(content, "COSMIC") -> "critical"
      String.contains?(content, "P1") or String.contains?(content, "HIGH") -> "high"
      true -> "normal"
    end
  end

  defp extract_parameters(content) do
    # Extract parameters from content (simplified - look for $1, $2 patterns or ### Parameters sections)
    case Regex.scan(~r/\$(\d+)/, content) do
      [] -> []
      matches ->
        matches
        |> Enum.map(fn [_, num] -> String.to_integer(num) end)
        |> Enum.uniq()
        |> Enum.sort()
        |> Enum.map(fn num -> %{position: num, name: "arg#{num}", required: num == 1} end)
    end
  end

  defp extract_examples(content) do
    # Try to find example sections
    case Regex.run(~r/##\s+(?:Usage )?Examples?\s*\n(.*?)(?=\n##|\z)/s, content) do
      [_, examples_text] ->
        examples_text
        |> String.split("\n")
        |> Enum.filter(fn line -> String.starts_with?(String.trim(line), "/") end)
        |> Enum.take(3)

      nil -> []
    end
  end

  defp generate_aiad_command(spec, opts) do
    output_filename = "#{spec.id}.cmd.md"
    output_path = Path.join(@aiad_commands_dir, output_filename)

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
        IO.puts("\n--- Preview (first 40 lines) ---")
        content
        |> String.split("\n")
        |> Enum.take(40)
        |> Enum.each(&IO.puts/1)
        IO.puts("--- End preview ---\n")
        {:ok, :dry_run}
      else
        case File.write(output_path, content) do
          :ok ->
            IO.puts("✅ Created: #{output_path}")
            validate_aiad_command(output_path)
            {:ok, output_path}

          {:error, reason} ->
            IO.puts("❌ Failed to write #{output_path}: #{inspect(reason)}")
            {:error, reason}
        end
      end
    end
  end

  defp generate_aiad_markdown(spec) do
    tools_list = String.split(spec.tools, ",") |> Enum.map(&String.trim/1)

    parameters_yaml = if length(spec.parameters) > 0 do
      params_str = Enum.map_join(spec.parameters, "\n", fn param ->
        """
            - name: "#{param.name}"
              position: #{param.position}
              required: #{param.required}
              type: "string"
        """
      end)
      "\n      parameters:\n#{params_str}"
    else
      ""
    end

    examples_md = if length(spec.examples) > 0 do
      """
      ## Usage Examples

      #{Enum.map_join(spec.examples, "\n\n", fn ex -> "```bash\n#{ex}\n```" end)}
      """
    else
      ""
    end

    """
    # #{spec.name} - Command Specification

    **Command**: `#{spec.name}`
    **Agent**: `#{spec.agent}`
    **Category**: #{spec.category}
    **Priority**: #{spec.priority}

    ## Description

    #{spec.description}

    ## Command Specification

    ```command-spec yaml
    command-spec:
      id: "#{spec.id}"
      name: "#{spec.name}"
      version: "1.0.0"
      agent: "#{spec.agent}"

      invocation:
        prefix: "/"
        argument_hint: "#{spec.argument_hint}"
        model: "#{spec.model}"
        tools: [#{Enum.join(tools_list, ", ")}]#{parameters_yaml}

      metadata:
        category: "#{spec.category}"
        priority: "#{spec.priority}"
        source: "#{spec.source_path}"
        migrated_at: "#{DateTime.utc_now() |> DateTime.to_iso8601()}"
        migration_tool: "strategic-command-migrator"
        aiad_version: "1.0.0"
    ```

    ## Agent Association

    This command invokes the **#{spec.agent}** agent, which provides:
    - Strategic execution capabilities
    - Expert domain knowledge
    - Coordinated multi-agent workflows
    - Quality-assured deliverables

    #{if length(spec.parameters) > 0 do
      """
      ## Parameters

      #{Enum.map_join(spec.parameters, "\n", fn p ->
        required_text = if p.required, do: "(required)", else: "(optional)"
        "- **$#{p.position}** (#{p.name}): #{required_text}"
      end)}
      """
    else
      ""
    end}

    #{examples_md}

    ## Original Documentation

    #{spec.main_content}

    ---

    **Migration Information**:
    - **Source**: #{spec.source_path}
    - **Migrated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    - **Tool**: Strategic Command Migrator (Wave 1)
    - **AIAD Version**: 1.0.0
    """
  end

  defp validate_aiad_command(_command_path) do
    IO.puts("\n🔍 Validating AIAD command...")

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

    ⚡ Strategic Command Migrator - ARCHER SUPREME Wave 1

    Convert command documentation from .claude/commands/ to AIAD format

    Usage:
      elixir .aiad/tools/migrate-from-claude-commands.exs <command-file-path> [options]

    Options:
      --dry-run, -d    Show what would be created without writing files
      --force, -f      Overwrite existing command files

    Examples:
      # Migrate /archer-supreme command
      elixir .aiad/tools/migrate-from-claude-commands.exs .claude/commands/archer-supreme.md

      # Dry run for /orchestrate
      elixir .aiad/tools/migrate-from-claude-commands.exs .claude/commands/orchestrate.md --dry-run

      # Force overwrite
      elixir .aiad/tools/migrate-from-claude-commands.exs .claude/commands/emergency.md --force

    Wave 1 Target Commands:
      1. /orchestrate           (.claude/commands/orchestrate.md)
      2. /archer-supreme        (.claude/commands/archer-supreme.md)
      3. /emergency             (.claude/commands/emergency.md)
      4. /focus                 (.claude/commands/focus.md)
      5. /operation-order       (.claude/commands/operation-order.md)
      6. /brainstorm            (.claude/commands/brainstorm.md)
      7. /ask                   (.claude/commands/ask.md)
      8. /review                (.claude/commands/review.md)

    Output:
      Creates .cmd.md files in .aiad/commands/ directory with full AIAD compliance

    """)
  end
end

# Run the migrator
StrategicCommandMigrator.main(System.argv())

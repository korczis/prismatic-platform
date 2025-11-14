#!/usr/bin/env elixir

# Command Migration Tool
# Converts command documentation from COMMAND_REGISTRY.md to .cmd.md format
#
# Usage:
#   elixir .aiad/tools/migrate-command.exs <command-name>
#   elixir .aiad/tools/migrate-command.exs orchestrate
#
# Options:
#   --dry-run    Show what would be created without writing files
#   --force      Overwrite existing command files
#   --all        Migrate all commands from registry

defmodule CommandMigrator do
  @moduledoc """
  Migrates command documentation from COMMAND_REGISTRY.md to AIAD .cmd.md format.

  Extracts:
  - Command name and description
  - Parameters and options
  - Agent associations
  - Usage examples
  - Pipeline references

  Generates:
  - Properly formatted .cmd.md file
  - Machine-readable command-spec YAML block
  - Parameter validation rules
  - Comprehensive usage documentation
  """

  @command_registry_path ".claude/COMMAND_REGISTRY.md"
  @aiad_commands_dir ".aiad/commands"

  def main(args) do
    {opts, args, _} = OptionParser.parse(args,
      switches: [dry_run: :boolean, force: :boolean, all: :boolean],
      aliases: [d: :dry_run, f: :force, a: :all]
    )

    cond do
      opts[:all] ->
        migrate_all_commands(opts)

      length(args) == 0 ->
        print_usage()
        System.halt(1)

      true ->
        command_name = List.first(args)
        migrate_command(command_name, opts)
    end
  end

  defp migrate_command(command_name, opts) do
    IO.puts("\n🔄 Migrating command: /#{command_name}")

    case File.read(@command_registry_path) do
      {:ok, registry_content} ->
        case extract_command_info(registry_content, command_name) do
          {:ok, command_info} ->
            generate_command_file(command_info, opts)

          {:error, :not_found} ->
            IO.puts("❌ Command '/#{command_name}' not found in COMMAND_REGISTRY.md")
            IO.puts("\n💡 Tip: Use --all to see all available commands")
            System.halt(1)
        end

      {:error, reason} ->
        IO.puts("❌ Failed to read #{@command_registry_path}: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp migrate_all_commands(opts) do
    IO.puts("\n🔄 Migrating all commands from COMMAND_REGISTRY.md")

    case File.read(@command_registry_path) do
      {:ok, registry_content} ->
        commands = list_all_commands(registry_content)

        IO.puts("\n📋 Found #{length(commands)} commands:")
        Enum.each(commands, fn name -> IO.puts("   - /#{name}") end)

        if opts[:dry_run] do
          IO.puts("\n✅ Dry run complete - no files written")
        else
          IO.puts("\n⚙️  Starting migration...")

          results = Enum.map(commands, fn command_name ->
            case extract_command_info(registry_content, command_name) do
              {:ok, command_info} ->
                generate_command_file(command_info, opts)
                {:ok, command_name}

              {:error, reason} ->
                {:error, command_name, reason}
            end
          end)

          successes = Enum.count(results, &match?({:ok, _}, &1))
          failures = Enum.count(results, &match?({:error, _, _}, &1))

          IO.puts("\n✅ Migration complete:")
          IO.puts("   - Successful: #{successes}")
          IO.puts("   - Failed: #{failures}")
        end

      {:error, reason} ->
        IO.puts("❌ Failed to read #{@command_registry_path}: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp extract_command_info(registry_content, command_name) do
    # Look for command section headers (e.g., "### /command-name")
    command_pattern = ~r/###\s+`?\/#{Regex.escape(command_name)}`?\s*\n(.*?)(?=\n###|\z)/s

    case Regex.run(command_pattern, registry_content, capture: :all) do
      [_full_match, content] ->
        parse_command_section(command_name, content)

      nil ->
        {:error, :not_found}
    end
  end

  defp parse_command_section(command_name, content) do
    info = %{
      id: command_name,
      name: "/#{command_name}",
      description: extract_description(content),
      agent: extract_agent(content, command_name),
      parameters: extract_parameters(content),
      options: extract_options(content),
      category: extract_category(content),
      priority: extract_priority(content),
      examples: extract_examples(content),
      pipeline: infer_pipeline(command_name)
    }

    {:ok, info}
  end

  defp extract_description(content) do
    case Regex.run(~r/\*\*Description\*\*:\s*(.+?)(?:\n\n|\n\*\*)/s, content) do
      [_, desc] -> String.trim(desc)
      nil ->
        content
        |> String.split("\n")
        |> Enum.find("", fn line ->
          line = String.trim(line)
          line != "" and not String.starts_with?(line, "#") and not String.starts_with?(line, "**")
        end)
        |> String.trim()
    end
  end

  defp extract_agent(content, command_name) do
    case Regex.run(~r/\*\*Agent\*\*:\s*`?([a-z0-9-]+)`?/i, content) do
      [_, agent] -> agent
      nil -> infer_agent_from_command(command_name)
    end
  end

  defp infer_agent_from_command(command_name) do
    # Infer agent based on command name patterns
    cond do
      String.contains?(command_name, "supreme") -> "supreme-commander"
      String.contains?(command_name, "archer") -> "archer-supreme"
      String.contains?(command_name, "orchestrate") -> "unified-orchestrator"
      String.contains?(command_name, "investigate") -> "investigation-coordinator"
      String.contains?(command_name, "code") -> "code-specialist"
      String.contains?(command_name, "test") -> "test-specialist"
      String.contains?(command_name, "deploy") -> "deployment-specialist"
      true -> "#{command_name}-specialist"
    end
  end

  defp extract_parameters(content) do
    case Regex.run(~r/\*\*Parameters?\*\*:\s*\n((?:[-*]\s+.+?\n)+)/s, content) do
      [_, params_text] ->
        params_text
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.starts_with?(&1, "-") or String.starts_with?(&1, "*")))
        |> Enum.map(&parse_parameter/1)
        |> Enum.reject(&(&1 == nil))

      nil -> []
    end
  end

  defp parse_parameter(line) do
    line = line |> String.trim_leading("-") |> String.trim_leading("*") |> String.trim()

    case Regex.run(~r/`([^`]+)`\s*[-:]?\s*(.*)/, line) do
      [_, name, description] ->
        %{
          name: String.trim(name),
          description: String.trim(description),
          required: !String.contains?(line, "optional"),
          type: infer_parameter_type(description)
        }

      nil ->
        nil
    end
  end

  defp infer_parameter_type(description) do
    cond do
      String.contains?(description, "path") or String.contains?(description, "file") -> "string"
      String.contains?(description, "number") or String.contains?(description, "count") -> "number"
      String.contains?(description, "true") or String.contains?(description, "false") -> "boolean"
      String.contains?(description, "list") or String.contains?(description, "array") -> "array"
      true -> "string"
    end
  end

  defp extract_options(content) do
    case Regex.run(~r/\*\*Options?\*\*:\s*\n((?:[-*]\s+.+?\n)+)/s, content) do
      [_, options_text] ->
        options_text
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

  defp extract_category(content) do
    cond do
      String.contains?(content, "Strategic") or String.contains?(content, "Command") -> "strategic"
      String.contains?(content, "Development") or String.contains?(content, "Code") -> "development"
      String.contains?(content, "Intelligence") or String.contains?(content, "OSINT") -> "intelligence"
      String.contains?(content, "Deploy") or String.contains?(content, "Operations") -> "operations"
      String.contains?(content, "Architecture") or String.contains?(content, "Design") -> "architecture"
      true -> "general"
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
    case Regex.run(~r/\*\*Examples?\*\*:\s*\n((?:[-*`]\s+.+?\n)+)/s, content) do
      [_, examples_text] ->
        examples_text
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.starts_with?(&1, "-") or String.starts_with?(&1, "*") or String.starts_with?(&1, "`")))
        |> Enum.map(fn line ->
          line
          |> String.trim_leading("-")
          |> String.trim_leading("*")
          |> String.trim_leading("`")
          |> String.trim_trailing("`")
          |> String.trim()
        end)
        |> Enum.reject(&(&1 == ""))

      nil -> []
    end
  end

  defp infer_pipeline(command_name) do
    # Infer pipeline based on command patterns
    cond do
      String.contains?(command_name, "orchestrate") -> "orchestration"
      String.contains?(command_name, "investigate") -> "investigation"
      String.contains?(command_name, "code") -> "development"
      String.contains?(command_name, "test") -> "testing"
      String.contains?(command_name, "deploy") -> "deployment"
      true -> nil
    end
  end

  defp generate_command_file(command_info, opts) do
    output_path = Path.join(@aiad_commands_dir, "#{command_info.id}.cmd.md")

    if File.exists?(output_path) and not opts[:force] do
      IO.puts("⚠️  File already exists: #{output_path}")
      IO.puts("   Use --force to overwrite")
      return {:error, :exists}
    end

    content = generate_command_markdown(command_info)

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

  defp generate_command_markdown(info) do
    """
    # #{info.name} Command

    **Category**: #{info.category}
    **Priority**: #{info.priority}
    **Agent**: #{info.agent}

    ## Description

    #{info.description}

    ## Command Specification

    ```command-spec yaml
    command-spec:
      name: #{info.name}
      id: #{info.id}
      version: 1.0.0
      agent: #{info.agent}
      category: #{info.category}
      priority: #{info.priority}

      parameters:
    #{if length(info.parameters) > 0 do
      Enum.map_join(info.parameters, "\n", fn param ->
        """
            - name: "#{param.name}"
              type: #{param.type}
              required: #{param.required}
              description: "#{param.description}"
        """
      end)
    else
      "    []"
    end}

    #{if info.pipeline do
      "  pipeline: #{info.pipeline}"
    else
      ""
    end}

      usage: "#{info.name}#{if length(info.parameters) > 0, do: " <#{Enum.map_join(info.parameters, "> <", & &1.name)}>", else: ""}"

      metadata:
        generated_by: aiad-migrator
        generated_at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
        source: .claude/COMMAND_REGISTRY.md
    ```

    #{if length(info.parameters) > 0 do
      """
      ## Parameters

      #{Enum.map_join(info.parameters, "\n\n", fn param ->
        """
        **`#{param.name}`** (#{param.type})#{if param.required, do: " *required*", else: " *optional*"}
        #{param.description}
        """
      end)}
      """
    else
      ""
    end}

    #{if length(info.options) > 0 do
      """
      ## Options

      #{Enum.map_join(info.options, "\n", fn opt -> "- #{opt}" end)}
      """
    else
      ""
    end}

    #{if length(info.examples) > 0 do
      """
      ## Usage Examples

      #{Enum.map_join(info.examples, "\n\n", fn example -> "```\n#{example}\n```" end)}
      """
    else
      ""
    end}

    ## Integration

    This command integrates with:
    - AIAD ecosystem via manifest.toml
    - Claude Code command system
    - Agent: #{info.agent}
    #{if info.pipeline, do: "- Pipeline: #{info.pipeline}", else: ""}

    ## Quality Standards

    - Response time: < 5 seconds for command parsing
    - Validation: 100% parameter validation
    - Error handling: Comprehensive error messages
    - Documentation: Complete with examples

    ---

    **Generated by**: AIAD Migration Tool
    **Last Updated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    """
  end

  defp list_all_commands(registry_content) do
    Regex.scan(~r/###\s+`?\/([a-z0-9-]+)`?\s*\n/, registry_content)
    |> Enum.map(fn [_, name] -> name end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp print_usage do
    IO.puts("""

    🔧 AIAD Command Migration Tool

    Convert command documentation from COMMAND_REGISTRY.md to AIAD .cmd.md format

    Usage:
      elixir .aiad/tools/migrate-command.exs <command-name> [options]
      elixir .aiad/tools/migrate-command.exs --all [options]

    Options:
      --dry-run, -d    Show what would be created without writing files
      --force, -f      Overwrite existing command files
      --all, -a        Migrate all commands from registry

    Examples:
      # Migrate single command
      elixir .aiad/tools/migrate-command.exs orchestrate

      # Dry run for single command
      elixir .aiad/tools/migrate-command.exs archer-supreme --dry-run

      # Migrate all commands
      elixir .aiad/tools/migrate-command.exs --all

      # Force overwrite all commands
      elixir .aiad/tools/migrate-command.exs --all --force

    Output:
      Creates .cmd.md files in .aiad/commands/ directory

    """)
  end
end

# Run the migrator
CommandMigrator.main(System.argv())

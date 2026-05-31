defmodule PrismaticClaude.ResourceRegistry.Parser do
  @moduledoc """
  Parser for extracting structured metadata from various resource file formats.

  Handles YAML frontmatter, JSON metadata, and custom AIAD format parsing to create
  searchable and queryable resource metadata structures.
  """

  require Logger

  @doc """
  Parse metadata from resource content based on resource type and file format.

  ## Examples

      iex> Parser.parse_metadata(agent_content, :agent, "path/to/agent.md")
      %{
        "name" => "Archer Supreme",
        "version" => "1.0.0",
        "domain" => "orchestration",
        "capabilities" => ["coordination", "strategy"],
        "commands" => ["orchestrate", "command"]
      }

      iex> Parser.parse_metadata(json_content, :metadata, "path/to/config.json")
      %{"key" => "value", "nested" => %{"data" => true}}
  """
  @spec parse_metadata(String.t(), atom(), String.t()) :: map()
  def parse_metadata(content, type, file_path) do
    extension = Path.extname(file_path)

    try do
      case extension do
        ".md" ->
          parse_markdown_frontmatter(content, type)

        ".json" ->
          parse_json_metadata(content)

        ext when ext in [".yaml", ".yml"] ->
          parse_yaml_metadata(content)

        _ ->
          # Fallback: try to extract any recognizable patterns
          parse_generic_metadata(content, type)
      end
    rescue
      error ->
        Logger.warning("Failed to parse metadata from #{file_path}: #{inspect(error)}")
        %{}
    end
  end

  ## Private Functions

  defp parse_markdown_frontmatter(content, type) do
    case extract_yaml_frontmatter(content) do
      {:ok, yaml_content} ->
        parse_yaml_string(yaml_content)
        |> enhance_with_content_analysis(content, type)

      :no_frontmatter ->
        # No frontmatter found, analyze content directly
        analyze_markdown_content(content, type)
    end
  end

  defp extract_yaml_frontmatter(content) do
    # Look for YAML frontmatter between --- markers
    case Regex.run(~r/^---\s*\n(.*?)\n---\s*\n/s, content) do
      [_, yaml_content] ->
        {:ok, yaml_content}

      nil ->
        :no_frontmatter
    end
  end

  defp parse_yaml_string(yaml_content) do
    case YamlElixir.read_from_string(yaml_content) do
      {:ok, parsed} when is_map(parsed) ->
        parsed

      {:ok, parsed} ->
        %{"content" => parsed}

      {:error, reason} ->
        Logger.debug("YAML parsing failed: #{inspect(reason)}")
        %{}
    end
  rescue
    error ->
      Logger.debug("YAML parsing error: #{inspect(error)}")
      %{}
  end

  defp parse_json_metadata(content) do
    case Jason.decode(content) do
      {:ok, parsed} when is_map(parsed) ->
        parsed

      {:ok, parsed} ->
        %{"content" => parsed}

      {:error, reason} ->
        Logger.debug("JSON parsing failed: #{inspect(reason)}")
        %{}
    end
  end

  defp parse_yaml_metadata(content) do
    parse_yaml_string(content)
  end

  defp parse_generic_metadata(content, type) do
    # Extract common patterns from content
    metadata = %{}

    metadata
    |> extract_version_info(content)
    |> extract_title_info(content)
    |> extract_tags_info(content)
    |> extract_type_specific_patterns(content, type)
  end

  defp analyze_markdown_content(content, type) do
    metadata = %{}

    metadata
    |> extract_title_from_markdown(content)
    |> extract_description_from_markdown(content)
    |> extract_headings_from_markdown(content)
    |> extract_version_info(content)
    |> extract_tags_info(content)
    |> extract_type_specific_patterns(content, type)
  end

  defp enhance_with_content_analysis(metadata, content, type) do
    metadata
    |> extract_headings_from_markdown(content)
    |> extract_type_specific_patterns(content, type)
  end

  defp extract_title_from_markdown(metadata, content) do
    # Look for # Title at the beginning or after frontmatter
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] ->
        Map.put(metadata, "title", String.trim(title))

      nil ->
        metadata
    end
  end

  defp extract_description_from_markdown(metadata, content) do
    # Look for description after title
    case Regex.run(~r/^#\s+.+\n\s*\n([^#\n]+)/m, content) do
      [_, description] ->
        Map.put(metadata, "description", String.trim(description))

      nil ->
        metadata
    end
  end

  defp extract_headings_from_markdown(metadata, content) do
    headings =
      Regex.scan(~r/^(\#{1,6})\s+(.+)$/m, content)
      |> Enum.map(fn [_, hashes, title] ->
        %{level: String.length(hashes), title: String.trim(title)}
      end)

    if headings == [] do
      metadata
    else
      Map.put(metadata, "headings", headings)
    end
  end

  defp extract_version_info(metadata, content) do
    # Look for version patterns
    case Regex.run(~r/version[:\s]*([0-9]+\.[0-9]+\.[0-9]+)/i, content) do
      [_, version] ->
        Map.put(metadata, "version", version)

      nil ->
        metadata
    end
  end

  defp extract_title_info(metadata, content) do
    # Look for title patterns
    case Regex.run(~r/title[:\s]*(.+)/i, content) do
      [_, title] ->
        Map.put(metadata, "title", String.trim(title))

      nil ->
        metadata
    end
  end

  defp extract_tags_info(metadata, content) do
    # Look for tags patterns
    tags_patterns = [
      ~r/tags[:\s]*\[([^\]]+)\]/i,
      ~r/tags[:\s]*(.+)/i
    ]

    Enum.reduce(tags_patterns, metadata, fn pattern, acc ->
      case Regex.run(pattern, content) do
        [_, tags_str] ->
          tags =
            tags_str
            |> String.split(~r/[,;\s]+/)
            |> Enum.map(&String.trim/1)
            |> Enum.reject(&(&1 == ""))
            |> Enum.map(&String.replace(&1, ~r/["\[\]]/, ""))

          if tags == [] do
            acc
          else
            Map.put(acc, "tags", tags)
          end

        nil ->
          acc
      end
    end)
  end

  defp extract_type_specific_patterns(metadata, content, :agent) do
    metadata
    |> extract_agent_patterns(content)
  end

  defp extract_type_specific_patterns(metadata, content, :command) do
    metadata
    |> extract_command_patterns(content)
  end

  defp extract_type_specific_patterns(metadata, content, :policy) do
    metadata
    |> extract_policy_patterns(content)
  end

  defp extract_type_specific_patterns(metadata, content, :workflow) do
    metadata
    |> extract_workflow_patterns(content)
  end

  defp extract_type_specific_patterns(metadata, _content, _type) do
    metadata
  end

  defp extract_agent_patterns(metadata, content) do
    metadata
    |> extract_domain_info(content)
    |> extract_capabilities_info(content)
    |> extract_commands_info(content)
    |> extract_agent_type_info(content)
  end

  defp extract_command_patterns(metadata, content) do
    metadata
    |> extract_domain_info(content)
    |> extract_usage_info(content)
    |> extract_parameters_info(content)
    |> extract_examples_info(content)
  end

  defp extract_policy_patterns(metadata, content) do
    metadata
    |> extract_enforcement_info(content)
    |> extract_compliance_info(content)
  end

  defp extract_workflow_patterns(metadata, content) do
    metadata
    |> extract_steps_info(content)
    |> extract_triggers_info(content)
  end

  defp extract_domain_info(metadata, content) do
    # Look for domain patterns
    case Regex.run(~r/domain[:\s]*([^,\n]+)/i, content) do
      [_, domain] ->
        Map.put(metadata, "domain", String.trim(domain))

      nil ->
        metadata
    end
  end

  defp extract_capabilities_info(metadata, content) do
    # Look for capabilities patterns
    case Regex.run(~r/capabilities[:\s]*\[([^\]]+)\]/i, content) do
      [_, caps_str] ->
        capabilities =
          caps_str
          |> String.split(~r/[,;\n]+/)
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))
          |> Enum.map(&String.replace(&1, ~r/["']/, ""))

        Map.put(metadata, "capabilities", capabilities)

      nil ->
        metadata
    end
  end

  defp extract_commands_info(metadata, content) do
    # Look for commands patterns
    case Regex.run(~r/commands[:\s]*\[([^\]]+)\]/i, content) do
      [_, commands_str] ->
        commands =
          commands_str
          |> String.split(~r/[,;\n]+/)
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))
          |> Enum.map(&String.replace(&1, ~r/["']/, ""))

        Map.put(metadata, "commands", commands)

      nil ->
        metadata
    end
  end

  defp extract_agent_type_info(metadata, content) do
    # Look for agent type patterns
    case Regex.run(~r/agent[_\s]*type[:\s]*([^,\n]+)/i, content) do
      [_, agent_type] ->
        Map.put(metadata, "agent_type", String.trim(agent_type))

      nil ->
        metadata
    end
  end

  defp extract_usage_info(metadata, content) do
    # Look for usage patterns in commands
    case Regex.run(~r/usage[:\s]*([^\n]+)/i, content) do
      [_, usage] ->
        Map.put(metadata, "usage", String.trim(usage))

      nil ->
        metadata
    end
  end

  defp extract_parameters_info(metadata, content) do
    # Look for parameters section
    case Regex.run(~r/## Parameters\s*\n(.*?)(?=\n##|\n---|\z)/s, content) do
      [_, params_section] ->
        # Extract parameter information from the section
        params =
          Regex.scan(~r/[-*]\s*`([^`]+)`[^:]*:\s*([^\n]+)/m, params_section)
          |> Enum.map(fn [_, param, desc] -> %{name: param, description: String.trim(desc)} end)

        if params == [] do
          metadata
        else
          Map.put(metadata, "parameters", params)
        end

      nil ->
        metadata
    end
  end

  defp extract_examples_info(metadata, content) do
    # Look for examples section
    case Regex.run(~r/## Examples?\s*\n(.*?)(?=\n##|\n---|\z)/s, content) do
      [_, examples_section] ->
        # Extract code blocks as examples
        examples =
          Regex.scan(~r/```[^`]*\n([^`]+)```/m, examples_section)
          |> Enum.map(fn [_, example] -> String.trim(example) end)
          |> Enum.reject(&(&1 == ""))

        if examples == [] do
          metadata
        else
          Map.put(metadata, "examples", examples)
        end

      nil ->
        metadata
    end
  end

  defp extract_enforcement_info(metadata, content) do
    # Look for enforcement patterns in policies
    case Regex.run(~r/enforcement[:\s]*([^\n]+)/i, content) do
      [_, enforcement] ->
        Map.put(metadata, "enforcement", String.trim(enforcement))

      nil ->
        metadata
    end
  end

  defp extract_compliance_info(metadata, content) do
    # Look for compliance patterns in policies
    case Regex.run(~r/compliance[:\s]*([^\n]+)/i, content) do
      [_, compliance] ->
        Map.put(metadata, "compliance", String.trim(compliance))

      nil ->
        metadata
    end
  end

  defp extract_steps_info(metadata, content) do
    # Look for workflow steps
    steps =
      Regex.scan(~r/^\d+\.\s*(.+)$/m, content)
      |> Enum.map(fn [_, step] -> String.trim(step) end)
      |> Enum.reject(&(&1 == ""))

    if steps == [] do
      metadata
    else
      Map.put(metadata, "steps", steps)
    end
  end

  defp extract_triggers_info(metadata, content) do
    # Look for trigger patterns in workflows
    case Regex.run(~r/triggers?[:\s]*\[([^\]]+)\]/i, content) do
      [_, triggers_str] ->
        triggers =
          triggers_str
          |> String.split(~r/[,;\n]+/)
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))

        Map.put(metadata, "triggers", triggers)

      nil ->
        metadata
    end
  end
end

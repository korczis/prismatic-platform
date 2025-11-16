defmodule AIAD.Bridge.Parser do
  @moduledoc """
  Parse existing agent documentation into AIAD format.

  Supports multiple formats:
  - AGENTS.md (project guidelines)
  - AGENT_REGISTRY.md (detailed agent specifications)
  - Custom agent documentation

  ## Examples

      # Parse AGENTS.md
      {:ok, data} = AIAD.Bridge.Parser.parse_agents_md("AGENTS.md")

      # Parse AGENT_REGISTRY.md
      {:ok, agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")

      # Convert to AIAD format
      aiad_agent = AIAD.Bridge.Parser.to_aiad_format(agent)
  """

  @doc """
  Parse AGENTS.md file.

  Returns:
    {:ok, %{
      guidelines: [...],
      conventions: [...],
      agents: [...]  # Extracted agent info if any
    }}
  """
  @spec parse_agents_md(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_agents_md(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        {:ok, parse_agents_md_content(content)}

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Parse AGENT_REGISTRY.md file.

  Returns:
    {:ok, [
      %{
        id: "estimator-specialist",
        name: "Estimator Specialist",
        roles: ["estimation"],
        capabilities: ["statistical_analysis"],
        ...
      }
    ]}
  """
  @spec parse_agent_registry(String.t()) :: {:ok, list()} | {:error, term()}
  def parse_agent_registry(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        {:ok, parse_agent_registry_content(content)}

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Parse custom agent documentation.

  Auto-detects format and extracts agent information.
  """
  @spec parse_custom(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_custom(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        format = detect_format(content)
        {:ok, parse_custom_content(content, format)}

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Convert parsed agent to AIAD format.
  """
  @spec to_aiad_format(map()) :: map()
  def to_aiad_format(agent) do
    %{
      "id" => normalize_id(agent),
      "version" => Map.get(agent, "version", "1.0.0"),
      "name" => Map.get(agent, "name", format_name(agent)),
      "roles" => normalize_roles(agent),
      "capabilities" => normalize_capabilities(agent),
      "description" => Map.get(agent, "description", ""),
      "source" => Map.get(agent, "source", "imported"),
      "metadata" => extract_metadata(agent)
    }
  end

  # Private functions

  defp parse_agents_md_content(content) do
    lines = String.split(content, "\n")

    %{
      "type" => "project_guidelines",
      "guidelines" => extract_guidelines(lines),
      "conventions" => extract_conventions(lines),
      "rules" => extract_rules(lines),
      # AGENTS.md doesn't typically contain agents
      "agents" => []
    }
  end

  defp parse_agent_registry_content(content) do
    lines = String.split(content, "\n")

    # Extract all agent sections
    lines
    |> extract_agent_sections()
    |> Enum.map(&parse_agent_section/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_guidelines(lines) do
    extract_sections(lines, [
      "## Project guidelines",
      "## Elixir guidelines",
      "## Phoenix guidelines",
      "## Ecto Guidelines"
    ])
  end

  defp extract_conventions(lines) do
    extract_sections(lines, [
      "### JS and CSS guidelines",
      "### UI/UX & design guidelines",
      "## Mix guidelines"
    ])
  end

  defp extract_rules(lines) do
    lines
    |> Enum.filter(fn line -> String.starts_with?(line, "- **") end)
    |> Enum.map(&String.trim/1)
  end

  defp extract_sections(lines, section_headers) do
    section_headers
    |> Enum.flat_map(fn header ->
      case find_section(lines, header) do
        nil -> []
        section_lines -> [%{"header" => header, "content" => Enum.join(section_lines, "\n")}]
      end
    end)
  end

  defp find_section(lines, header) do
    case Enum.find_index(lines, fn line -> String.starts_with?(line, header) end) do
      nil ->
        nil

      start_idx ->
        # Find end of section (next header or end of file)
        end_idx =
          lines
          |> Enum.drop(start_idx + 1)
          |> Enum.find_index(fn line -> String.starts_with?(line, "#") end)

        case end_idx do
          nil -> Enum.drop(lines, start_idx + 1)
          idx -> Enum.slice(lines, (start_idx + 1)..(start_idx + idx))
        end
    end
  end

  defp extract_agent_sections(lines) do
    # Find all agent headers (various formats):
    # - "## Agent:" format
    # - "#### **Agent Name**" format (AGENT_REGISTRY.md)
    # - "- [Agent Name](path)" format (index entries)
    lines
    |> Enum.with_index()
    |> Enum.filter(fn {line, _idx} ->
      String.match?(line, ~r/^##\s+Agent:\s+/) or
        String.match?(line, ~r/^###\s+Agent:\s+/) or
        String.match?(line, ~r/^####\s+\*\*.*\*\*/) or
        String.match?(line, ~r/^-\s+\[.*\]\(\.\/agents\//)
    end)
    |> Enum.map(fn {_line, start_idx} ->
      # Find next agent header or major section
      # Look for: next #### header, ## header, or "---" separator followed by ####
      remaining = Enum.drop(lines, start_idx + 1)

      end_idx =
        Enum.find_index(remaining, fn line ->
          # Next major section (##)
          String.match?(line, ~r/^##\s+Agent:\s+/) or
            String.match?(line, ~r/^####\s+\*\*.*\*\*/) or
            String.match?(line, ~r/^##\s+[^#]/)
        end)

      case end_idx do
        nil ->
          Enum.drop(lines, start_idx)

        # Next agent is immediate
        0 ->
          [Enum.at(lines, start_idx)]

        idx ->
          # Include all lines up to (but not including) the next agent
          section = Enum.slice(lines, start_idx..(start_idx + idx - 1))

          # Remove trailing "---" separator if present
          section
          |> Enum.reverse()
          |> Enum.drop_while(fn line -> String.trim(line) == "" or line == "---" end)
          |> Enum.reverse()
      end
    end)
  end

  defp parse_agent_section(section_lines) do
    # Extract agent ID from header
    header = List.first(section_lines, "")
    agent_id = extract_agent_id(header)

    if agent_id do
      # Extract capabilities from both inline and list formats
      # Use case to handle empty lists correctly ([] is truthy in Elixir!)
      capabilities =
        case extract_field(section_lines, "Capabilities") do
          [] ->
            extract_list_section(section_lines, "Combat Capabilities") ||
              extract_list_section(section_lines, "Mission Types") || []

          caps when is_list(caps) ->
            caps
        end

      roles =
        case extract_field(section_lines, "Role") do
          [] -> extract_field(section_lines, "Domain") || []
          r when is_list(r) -> r
        end

      %{
        "id" => agent_id,
        "name" => format_agent_name(agent_id),
        "roles" => roles,
        "capabilities" => capabilities,
        "priority" => extract_single_field(section_lines, "Priority"),
        "classification" => extract_single_field(section_lines, "Classification"),
        "authority" =>
          extract_single_field(section_lines, "Authority") ||
            extract_single_field(section_lines, "Authority Level"),
        "specialization" => extract_single_field(section_lines, "Specialization"),
        "call_sign" => extract_single_field(section_lines, "Call"),
        "description" => extract_description(section_lines),
        "usage" => extract_usage(section_lines),
        "configuration" => extract_configuration(section_lines),
        "source" => "AGENT_REGISTRY.md"
      }
    else
      nil
    end
  end

  defp extract_agent_id(header) do
    cond do
      # Format: "## Agent: agent-id"
      String.match?(header, ~r/^##\s+Agent:\s+/) ->
        case Regex.run(~r/##\s+Agent:\s+(.+)/, header) do
          [_, id] -> String.trim(id)
          _ -> nil
        end

      # Format: "#### **Agent Name**"
      String.match?(header, ~r/^####\s+\*\*.*\*\*/) ->
        case Regex.run(~r/####\s+\*\*(.*)\*\*/, header) do
          [_, name] -> agent_name_to_id(String.trim(name))
          _ -> nil
        end

      # Format: "- [Agent Name](path/agent-id.md)"
      String.match?(header, ~r/^-\s+\[.*\]\(.*\.md\)/) ->
        case Regex.run(~r/-\s+\[.*\]\(\.\/agents\/.*\/(.*)\.md\)/, header) do
          [_, id] ->
            String.trim(id)

          _ ->
            # Try simple format: "- [Name](agent-id.md)"
            case Regex.run(~r/-\s+\[.*\]\((.*)\.md\)/, header) do
              [_, id] -> String.trim(id)
              _ -> nil
            end
        end

      true ->
        nil
    end
  end

  defp agent_name_to_id(name) do
    name
    |> String.downcase()
    # Remove special chars
    |> String.replace(~r/[^\w\s-]/, "")
    # Spaces to dashes
    |> String.replace(~r/\s+/, "-")
  end

  defp format_agent_name(id) do
    id
    |> String.replace("-", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp extract_field(lines, field_name) do
    # Look for "**Field**: value1, value2" or "**Field**: value"
    lines
    |> Enum.find_value([], fn line ->
      # Try multiple patterns
      patterns = [
        # Standard format
        ~r/\*\*#{field_name}\*\*:\s*(.+)/,
        # Without bold
        ~r/#{field_name}:\s*(.+)/,
        # With "Level"
        ~r/\*\*#{field_name} Level\*\*:\s*(.+)/
      ]

      patterns
      |> Enum.find_value(fn pattern ->
        case Regex.run(pattern, line) do
          [_, values] ->
            values
            |> String.split(",")
            |> Enum.map(&String.trim/1)

          _ ->
            nil
        end
      end)
    end)
  end

  defp extract_single_field(lines, field_name) do
    # Look for "**Field**: value"
    lines
    |> Enum.find_value(nil, fn line ->
      patterns = [
        ~r/\*\*#{field_name}\*\*:\s*(.+)/,
        ~r/#{field_name}:\s*(.+)/,
        ~r/\*\*#{field_name} Sign\*\*:\s*(.+)/,
        ~r/\*\*#{field_name} Level\*\*:\s*(.+)/
      ]

      patterns
      |> Enum.find_value(fn pattern ->
        case Regex.run(pattern, line) do
          [_, value] -> String.trim(value)
          _ -> nil
        end
      end)
    end)
  end

  defp extract_description(lines) do
    # Find first paragraph after header
    lines
    |> Enum.drop(1)
    |> Enum.take_while(fn line ->
      !String.starts_with?(line, "###") and
        !String.starts_with?(line, "**")
    end)
    |> Enum.reject(fn line -> String.trim(line) == "" end)
    |> Enum.join(" ")
    |> String.trim()
  end

  defp extract_usage(lines) do
    case find_section(lines, "### Usage") do
      nil ->
        nil

      usage_lines ->
        usage_lines
        |> Enum.reject(fn line -> String.trim(line) == "" end)
        |> Enum.join("\n")
        |> String.trim()
    end
  end

  defp extract_configuration(lines) do
    case find_section(lines, "### Configuration") do
      nil ->
        %{}

      config_lines ->
        config_lines
        |> Enum.filter(fn line -> String.starts_with?(line, "- ") end)
        |> Enum.map(fn line ->
          case String.split(String.trim_leading(line, "- "), ": ", parts: 2) do
            [key, value] -> {String.downcase(key), String.trim(value)}
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.into(%{})
    end
  end

  defp extract_list_section(lines, section_name) do
    # Find section header and extract following list items
    case Enum.find_index(lines, fn line ->
           String.contains?(line, "**#{section_name}**")
         end) do
      nil ->
        nil

      idx ->
        result =
          lines
          |> Enum.drop(idx + 1)
          |> Enum.take_while(fn line ->
            # Stop at next section header or markdown separator
            !String.starts_with?(line, "**") and
              !String.starts_with?(line, "##") and
              line != "---"
          end)
          |> Enum.filter(fn line -> String.starts_with?(line, "- ") end)
          |> Enum.map(fn line ->
            line
            |> String.trim_leading("- ")
            |> String.split(":")
            |> List.first()
            |> String.trim()
          end)
          |> Enum.reject(&(&1 == ""))

        if result == [], do: nil, else: result
    end
  end

  defp detect_format(content) do
    cond do
      String.contains?(content, "## Project guidelines") -> :agents_md
      String.contains?(content, "## Agent:") -> :agent_registry
      String.contains?(content, "```agent-spec") -> :aiad
      true -> :unknown
    end
  end

  defp parse_custom_content(content, format) do
    case format do
      :agents_md -> parse_agents_md_content(content)
      :agent_registry -> %{"agents" => parse_agent_registry_content(content)}
      :aiad -> %{"type" => "aiad", "content" => content}
      :unknown -> %{"type" => "unknown", "content" => content}
    end
  end

  defp normalize_id(agent) do
    # Convert various ID formats to AIAD standard
    id = Map.get(agent, "id", "unknown")

    # If ID contains spaces or mixed case, normalize it
    id
    |> String.downcase()
    |> String.replace(" ", "-")
    |> then(fn normalized_id ->
      # Add version if not present
      if String.contains?(normalized_id, ".v") do
        normalized_id
      else
        "#{normalized_id}.v1"
      end
    end)
  end

  defp format_name(agent) do
    case Map.get(agent, "name") do
      nil ->
        agent
        |> Map.get("id", "unknown")
        |> String.replace("-", " ")
        |> String.split(" ")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")

      name ->
        name
    end
  end

  defp normalize_roles(agent) do
    agent
    |> Map.get("roles", [])
    |> List.wrap()
    |> Enum.map(&String.downcase/1)
  end

  defp normalize_capabilities(agent) do
    agent
    |> Map.get("capabilities", [])
    |> List.wrap()
    |> Enum.map(&String.downcase/1)
  end

  defp extract_metadata(agent) do
    agent
    |> Map.drop(["id", "version", "name", "roles", "capabilities", "description", "source"])
    |> Enum.into(%{})
  end
end

defmodule AIAD.Bridge.RegistryParser do
  @moduledoc """
  Parse AGENT_REGISTRY.md format and detect changes for write-back operations.

  Handles bidirectional synchronization by parsing the registry markdown format
  and comparing it against AIAD source files to detect updates that need to be
  written back to .agent.md files.

  ## Features

  - Parse AGENT_REGISTRY.md structure
  - Extract agent metadata (name, description, tools, examples)
  - Detect changes since last sync
  - Generate change reports for write-back operations
  - Validate registry format consistency

  ## Examples

      # Parse registry file
      {:ok, agents} = AIAD.Bridge.RegistryParser.parse_registry(".claude/AGENT_REGISTRY.md")

      # Detect changes since last sync
      {:ok, changes} = AIAD.Bridge.RegistryParser.detect_registry_changes(
        registry_agents,
        aiad_agents
      )

      # Extract single agent entry
      {:ok, agent} = AIAD.Bridge.RegistryParser.parse_agent_entry(markdown_section)
  """

  require Logger

  @doc """
  Parse AGENT_REGISTRY.md file into structured agent data.

  Returns list of agent maps with extracted metadata.

  ## Options

  - `:validate` - Validate registry format (default: true)
  - `:extract_all` - Extract all metadata fields (default: true)

  ## Returns

  - `{:ok, [agent_map]}` - Successfully parsed agents
  - `{:error, reason}` - Parsing failed
  """
  @spec parse_registry(String.t(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def parse_registry(file_path, opts \\ []) do
    validate = Keyword.get(opts, :validate, true)

    with {:ok, content} <- File.read(file_path),
         {:ok, agents} <- parse_registry_content(content) do
      if validate do
        validate_registry_structure(agents)
      else
        {:ok, agents}
      end
    else
      {:error, :enoent} -> {:error, :registry_not_found}
      {:error, reason} -> {:error, {:parse_error, reason}}
    end
  end

  @doc """
  Parse registry content from string.

  Splits content into agent sections and parses each individually.

  ## Returns

  - `{:ok, [agent_map]}` - Successfully parsed agents
  - `{:error, reason}` - Parsing failed
  """
  @spec parse_registry_content(String.t()) :: {:ok, list(map())} | {:error, term()}
  def parse_registry_content(content) do
    try do
      # Split by agent headers (#### pattern)
      sections = split_into_agent_sections(content)

      # Parse each section
      agents =
        sections
        |> Enum.map(&parse_agent_section/1)
        |> Enum.filter(fn
          {:ok, _} -> true
          _ -> false
        end)
        |> Enum.map(fn {:ok, agent} -> agent end)

      {:ok, agents}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  @doc """
  Detect changes between registry and AIAD agents.

  Compares registry state with AIAD source files to identify:
  - Modified agents (description, tools, capabilities changed)
  - Metadata updates (version, authority, classification)
  - New fields added in registry

  ## Returns

  - `{:ok, %{modified: [...], unchanged: count}}` - Change report
  - `{:error, reason}` - Detection failed
  """
  @spec detect_registry_changes(list(map()), list(map())) ::
          {:ok, map()} | {:error, term()}
  def detect_registry_changes(registry_agents, aiad_agents) do
    # Build lookup maps by agent ID
    _registry_by_id =
      Map.new(registry_agents, fn agent ->
        {get_agent_id(agent), agent}
      end)

    aiad_by_id =
      Map.new(aiad_agents, fn agent ->
        {get_agent_id(agent), agent}
      end)

    # Find modified agents
    modified =
      registry_agents
      |> Enum.filter(fn registry_agent ->
        id = get_agent_id(registry_agent)
        aiad_agent = Map.get(aiad_by_id, id)

        aiad_agent && agent_modified?(registry_agent, aiad_agent)
      end)
      |> Enum.map(fn registry_agent ->
        id = get_agent_id(registry_agent)
        aiad_agent = Map.get(aiad_by_id, id)

        %{
          type: :modified,
          agent_id: id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          source: :registry,
          changes: detect_field_changes(registry_agent, aiad_agent)
        }
      end)

    # Count unchanged agents
    unchanged =
      registry_agents
      |> Enum.count(fn registry_agent ->
        id = get_agent_id(registry_agent)
        aiad_agent = Map.get(aiad_by_id, id)

        aiad_agent && not agent_modified?(registry_agent, aiad_agent)
      end)

    {:ok,
     %{
       modified: modified,
       unchanged: unchanged,
       total_changes: length(modified),
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Extract agent metadata from registry format.

  Parses agent section and extracts all relevant metadata fields.

  ## Returns

  - `{:ok, agent_map}` - Successfully extracted metadata
  - `{:error, reason}` - Extraction failed
  """
  @spec extract_agent_metadata(String.t()) :: {:ok, map()} | {:error, term()}
  def extract_agent_metadata(agent_section) do
    parse_agent_section(agent_section)
  end

  # Private functions

  defp split_into_agent_sections(content) do
    # Split by #### headers (agent entries)
    content
    |> String.split(~r/^####\s+/m)
    # Drop content before first agent
    |> Enum.drop(1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_agent_section(section) do
    try do
      # Extract agent header line
      lines = String.split(section, "\n")
      header_line = List.first(lines) || ""

      # Parse header: **AGENT NAME** (`agent-file.md`)
      agent_data = parse_agent_header(header_line)

      # Extract description (first paragraph after header)
      description = extract_description(lines)

      # Extract classification
      classification = extract_classification(section)

      # Extract domain
      domain = extract_domain(section)

      # Extract specialization
      specialization = extract_specialization(section)

      # Extract authority level
      authority = extract_authority(section)

      # Extract capabilities
      capabilities = extract_capabilities(section)

      # Extract responsibilities
      responsibilities = extract_responsibilities(section)

      # Extract tools
      tools = extract_tools(section)

      # Extract examples
      examples = extract_examples(section)

      # Build agent map
      agent =
        Map.merge(agent_data, %{
          description: description,
          classification: classification,
          domain: domain,
          specialization: specialization,
          authority: authority,
          capabilities: capabilities,
          responsibilities: responsibilities,
          tools: tools,
          examples: examples,
          source: :registry,
          parsed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      {:ok, agent}
    rescue
      e ->
        Logger.warning("Failed to parse agent section: #{Exception.message(e)}")
        {:error, :parse_failed}
    end
  end

  defp parse_agent_header(header_line) do
    # Pattern: **AGENT NAME** (`agent-file.md`)
    case Regex.run(~r/\*\*([^*]+)\*\*\s+\(`([^)]+)`\)/, header_line) do
      [_, name, file_ref] ->
        # Extract agent ID from file reference
        id =
          file_ref
          |> String.replace(".md", "")
          |> String.replace(".agent", "")
          |> String.trim()

        %{
          id: id,
          name: String.trim(name),
          file_ref: file_ref
        }

      _ ->
        # Fallback: use first word as ID
        name = header_line |> String.replace("**", "") |> String.trim()
        id = name |> String.downcase() |> String.replace(" ", "-")

        %{
          id: id,
          name: name,
          file_ref: "#{id}.agent.md"
        }
    end
  end

  defp extract_description(lines) do
    # Find first paragraph after header (non-empty line)
    lines
    |> Enum.drop(1)
    |> Enum.find("", fn line ->
      trimmed = String.trim(line)

      trimmed != "" && not String.starts_with?(trimmed, "**") &&
        not String.starts_with?(trimmed, "#")
    end)
    |> String.trim()
  end

  defp extract_classification(section) do
    case Regex.run(~r/\*\*Classification\*\*:\s*(.+)$/m, section) do
      [_, classification] -> String.trim(classification)
      _ -> nil
    end
  end

  defp extract_domain(section) do
    case Regex.run(~r/\*\*Domain\*\*:\s*(.+)$/m, section) do
      [_, domain] -> String.trim(domain)
      _ -> nil
    end
  end

  defp extract_specialization(section) do
    case Regex.run(~r/\*\*Specialization\*\*:\s*(.+)$/m, section) do
      [_, spec] -> String.trim(spec)
      _ -> nil
    end
  end

  defp extract_authority(section) do
    case Regex.run(~r/\*\*Authority\*\*:\s*(.+)$/m, section) do
      [_, authority] -> String.trim(authority)
      _ -> nil
    end
  end

  defp extract_capabilities(section) do
    # Find "**Capabilities**:" section and extract bullet points
    case Regex.run(~r/\*\*Capabilities\*\*:(.+?)(?=\n\*\*|\z)/s, section) do
      [_, cap_section] ->
        cap_section
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.starts_with?(&1, "-"))
        |> Enum.map(&String.replace(&1, ~r/^-\s*/, ""))
        |> Enum.reject(&(&1 == ""))

      _ ->
        []
    end
  end

  defp extract_responsibilities(section) do
    # Find "**Responsibilities**:" section and extract bullet points
    case Regex.run(~r/\*\*Responsibilities\*\*:(.+?)(?=\n\*\*|\z)/s, section) do
      [_, resp_section] ->
        resp_section
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.starts_with?(&1, "-"))
        |> Enum.map(&String.replace(&1, ~r/^-\s*/, ""))
        |> Enum.reject(&(&1 == ""))

      _ ->
        []
    end
  end

  defp extract_tools(section) do
    # Find "**Tools**:" section and extract bullet points
    case Regex.run(~r/\*\*Tools\*\*:(.+?)(?=\n\*\*|\z)/s, section) do
      [_, tools_section] ->
        tools_section
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.starts_with?(&1, "-"))
        |> Enum.map(&String.replace(&1, ~r/^-\s*/, ""))
        |> Enum.reject(&(&1 == ""))

      _ ->
        []
    end
  end

  defp extract_examples(section) do
    # Find code blocks after "**Examples**:" or "**Usage**:"
    case Regex.scan(~r/```(?:\w+)?\n(.+?)\n```/s, section) do
      [_ | _] = matches ->
        Enum.map(matches, fn [_, code] -> String.trim(code) end)

      _ ->
        []
    end
  end

  defp validate_registry_structure(agents) do
    # Validate each agent has required fields
    invalid_agents =
      Enum.filter(agents, fn agent ->
        not (Map.has_key?(agent, :id) && Map.has_key?(agent, :name))
      end)

    if Enum.empty?(invalid_agents) do
      {:ok, agents}
    else
      {:error, {:validation_failed, "#{length(invalid_agents)} agents missing required fields"}}
    end
  end

  defp get_agent_id(agent) do
    Map.get(agent, :id) || Map.get(agent, "id") || "unknown"
  end

  defp agent_modified?(registry_agent, aiad_agent) do
    # Compare key fields to detect modifications
    fields_to_compare = [:description, :capabilities, :responsibilities, :tools]

    Enum.any?(fields_to_compare, fn field ->
      registry_value = Map.get(registry_agent, field)
      aiad_value = Map.get(aiad_agent, field) || Map.get(aiad_agent, to_string(field))

      normalize_value(registry_value) != normalize_value(aiad_value)
    end)
  end

  defp detect_field_changes(registry_agent, aiad_agent) do
    fields_to_compare = [
      :description,
      :capabilities,
      :responsibilities,
      :tools,
      :classification,
      :domain,
      :specialization,
      :authority
    ]

    changes =
      fields_to_compare
      |> Enum.map(fn field ->
        registry_value = Map.get(registry_agent, field)
        aiad_value = Map.get(aiad_agent, field) || Map.get(aiad_agent, to_string(field))

        if normalize_value(registry_value) != normalize_value(aiad_value) do
          {field, %{old: aiad_value, new: registry_value}}
        else
          nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    changes
  end

  defp normalize_value(nil), do: nil

  defp normalize_value(value) when is_list(value) do
    Enum.map(value, &String.trim/1) |> Enum.sort()
  end

  defp normalize_value(value) when is_binary(value) do
    String.trim(value)
  end

  defp normalize_value(value), do: value
end

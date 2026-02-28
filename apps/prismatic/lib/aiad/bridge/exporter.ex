defmodule AIAD.Bridge.Exporter do
  @moduledoc """
  Export AIAD agents to AGENT_REGISTRY.md format.

  Provides write-back functionality for bidirectional sync between
  AIAD format and external agent registries.

  ## Features

  - Export single agent to registry markdown format
  - Export all agents with metadata preservation
  - Customizable export templates
  - Backup support before writing
  - Dry-run mode for previewing changes

  ## Examples

      # Export all agents
      {:ok, content} = AIAD.Bridge.Exporter.export_to_registry(context)
      File.write!(".claude/AGENT_REGISTRY.md", content)

      # Export with dry-run
      {:ok, preview} = AIAD.Bridge.Exporter.export_to_registry(context, dry_run: true)

      # Convert single agent
      markdown = AIAD.Bridge.Exporter.agent_to_registry_format(agent)
  """

  @doc """
  Export AIAD context to AGENT_REGISTRY.md format.

  ## Options

  - `:dry_run` - Preview without writing (default: false)
  - `:backup` - Create backup before writing (default: true)
  - `:sort_by` - Sort agents by field (:id, :authority, :name) (default: :id)
  - `:include_guidelines` - Include guidelines section (default: true)
  - `:format` - Export format (:registry_standard, :compact) (default: :registry_standard)

  ## Returns

  - `{:ok, content}` - Exported markdown content
  - `{:error, reason}` - Export failed
  """
  @spec export_to_registry(context :: map(), opts :: keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def export_to_registry(context, opts \\ []) do
    try do
      agents = extract_agents(context)
      sort_by = Keyword.get(opts, :sort_by, :id)
      format = Keyword.get(opts, :format, :registry_standard)

      # Sort agents
      sorted_agents = sort_agents(agents, sort_by)

      # Generate content
      content =
        case format do
          :registry_standard -> generate_registry_standard(sorted_agents, context, opts)
          :compact -> generate_registry_compact(sorted_agents, context, opts)
          _ -> generate_registry_standard(sorted_agents, context, opts)
        end

      {:ok, content}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  @doc """
  Convert single agent to AGENT_REGISTRY.md format.

  ## Examples

      agent = %{
        "id" => "estimator.v1",
        "version" => "1.0.0",
        "roles" => ["estimation", "planning"],
        "capabilities" => ["backlog-analysis", "complexity-estimation"],
        "description" => "Analyzes project backlog and estimates work"
      }

      markdown = AIAD.Bridge.Exporter.agent_to_registry_format(agent)
      # => "#### **ESTIMATOR** (`estimator-v1.md`)\\n..."
  """
  @spec agent_to_registry_format(agent :: map()) :: String.t()
  def agent_to_registry_format(agent) do
    # Extract and normalize agent data
    agent_data = extract_agent_fields(agent)

    # Build markdown sections
    lines = build_agent_header(agent_data)
    lines = add_agent_metadata(lines, agent_data)
    lines = add_agent_capabilities(lines, agent_data)
    lines = add_agent_footer(lines, agent_data)

    Enum.join(lines, "\n")
  end

  @doc """
  Write registry content to file with optional backup.

  ## Options

  - `:backup` - Create backup before writing (default: true)
  - `:backup_dir` - Directory for backups (default: ".aiad/.sync/backups/")

  ## Returns

  - `{:ok, result}` - Write successful, result contains paths
  - `{:error, reason}` - Write failed
  """
  @spec write_registry(content :: String.t(), path :: String.t(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def write_registry(content, path, opts \\ []) do
    backup = Keyword.get(opts, :backup, true)
    backup_dir = Keyword.get(opts, :backup_dir, ".aiad/.sync/backups/")

    try do
      # Create backup if requested
      backup_path =
        if backup and File.exists?(path) do
          timestamp =
            DateTime.utc_now()
            |> DateTime.truncate(:second)
            |> DateTime.to_iso8601()
            |> String.replace(":", "-")

          backup_file = "registry-before-#{timestamp}.md"
          backup_path = Path.join(backup_dir, backup_file)

          File.mkdir_p!(backup_dir)
          File.copy!(path, backup_path)
          backup_path
        else
          nil
        end

      # Write content
      File.write!(path, content)

      {:ok,
       %{
         updated: path,
         backup: backup_path,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  # Private functions

  defp extract_agents(context) do
    # Handle both atom and string keys
    agents = Map.get(context, :agents) || Map.get(context, "agents") || %{}

    # Convert to list of agents
    Enum.map(agents, fn
      {id, agent} when is_map(agent) ->
        # Ensure agent has ID
        agent
        |> Map.put("id", id)
        |> Map.put(:id, id)

      {id, _agent} ->
        %{"id" => id, :id => id}
    end)
  end

  defp sort_agents(agents, :id) do
    Enum.sort_by(agents, fn agent ->
      get_field(agent, "id") || get_field(agent, :id) || ""
    end)
  end

  defp sort_agents(agents, :authority) do
    authority_order = %{
      "supreme" => 1,
      "strategic" => 2,
      "tactical" => 3,
      "specialist" => 4,
      "standard" => 5
    }

    Enum.sort_by(agents, fn agent ->
      metadata = get_field(agent, "metadata") || get_field(agent, :metadata) || %{}

      authority =
        get_field(metadata, "authority") || get_field(metadata, :authority) || "standard"

      Map.get(authority_order, String.downcase(to_string(authority)), 99)
    end)
  end

  defp sort_agents(agents, :name) do
    Enum.sort_by(agents, fn agent ->
      name = get_field(agent, "name") || get_field(agent, :name)
      id = get_field(agent, "id") || get_field(agent, :id)
      name || format_name_from_id(id) || ""
    end)
  end

  defp generate_registry_standard(agents, context, opts) do
    include_guidelines = Keyword.get(opts, :include_guidelines, true)

    lines = []

    # Header
    lines =
      lines ++
        [
          "# AGENT REGISTRY",
          "",
          "**Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}",
          "**Source**: AIAD (.aiad/agents/)",
          "**Total Agents**: #{length(agents)}",
          "",
          "---",
          ""
        ]

    # Guidelines (if requested and available)
    lines =
      if include_guidelines do
        guidelines = extract_guidelines(context)

        if guidelines != [] do
          lines
          |> Kernel.++(["## Guidelines", ""])
          |> Kernel.++(guidelines)
          |> Kernel.++(["", "---", ""])
        else
          lines
        end
      else
        lines
      end

    # Agents section
    lines = lines ++ ["## Agents", ""]

    # Export each agent
    agent_sections =
      Enum.map(agents, fn agent ->
        agent_to_registry_format(agent)
      end)

    lines = lines ++ Enum.intersperse(agent_sections, "\n")

    # Footer
    lines =
      lines ++
        [
          "",
          "---",
          "",
          "*Generated by AIAD Bridge Exporter*",
          "*For more information: .aiad/README.md*"
        ]

    Enum.join(lines, "\n")
  end

  defp generate_registry_compact(agents, _context, _opts) do
    lines = ["# AGENT REGISTRY (Compact)", ""]

    agent_lines =
      Enum.map(agents, fn agent ->
        id = get_field(agent, "id") || get_field(agent, :id)
        name = get_field(agent, "name") || get_field(agent, :name) || format_name_from_id(id)
        version = get_field(agent, "version") || get_field(agent, :version) || "1.0.0"
        roles = get_field(agent, "roles") || get_field(agent, :roles) || []

        roles_str = if roles != [], do: " [#{Enum.join(roles, ", ")}]", else: ""
        "- **#{name}** (v#{version})#{roles_str}"
      end)

    lines = lines ++ agent_lines

    Enum.join(lines, "\n")
  end

  defp extract_guidelines(context) do
    guidelines = Map.get(context, :guidelines) || Map.get(context, "guidelines") || []

    Enum.flat_map(guidelines, fn guideline ->
      case guideline do
        %{"section" => section, "rules" => rules} when is_list(rules) ->
          [
            "### #{section}",
            ""
          ] ++ Enum.map(rules, fn rule -> "- #{rule}" end) ++ [""]

        %{section: section, rules: rules} when is_list(rules) ->
          [
            "### #{section}",
            ""
          ] ++ Enum.map(rules, fn rule -> "- #{rule}" end) ++ [""]

        _ ->
          []
      end
    end)
  end

  defp get_field(map, key) when is_map(map) do
    Map.get(map, key)
  end

  defp get_field(_, _), do: nil

  defp format_name_from_id(nil), do: "Unknown Agent"

  defp format_name_from_id(id) when is_binary(id) do
    id
    |> String.split(".")
    |> hd()
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_name_from_id(id), do: to_string(id)

  defp id_to_filename(nil), do: "unknown-agent.md"

  defp id_to_filename(id) when is_binary(id) do
    id
    |> String.replace(".", "-")
    |> Kernel.<>(".md")
  end

  defp id_to_filename(id), do: "#{id}.md"

  defp format_capability(cap) when is_binary(cap) do
    cap
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_capability(cap) when is_map(cap) do
    name = Map.get(cap, "name") || Map.get(cap, :name) || "Unknown"
    desc = Map.get(cap, "description") || Map.get(cap, :description)

    if desc do
      "#{format_capability(name)}: #{desc}"
    else
      format_capability(name)
    end
  end

  defp format_capability(cap), do: to_string(cap)

  # Helper functions for agent_to_registry_format

  defp extract_agent_fields(agent) do
    # Extract fields (handle both atom and string keys)
    id = get_field(agent, "id") || get_field(agent, :id)
    name = get_field(agent, "name") || get_field(agent, :name) || format_name_from_id(id)
    version = get_field(agent, "version") || get_field(agent, :version) || "1.0.0"
    roles = get_field(agent, "roles") || get_field(agent, :roles) || []
    capabilities = get_field(agent, "capabilities") || get_field(agent, :capabilities) || []
    description = get_field(agent, "description") || get_field(agent, :description) || ""
    tools = get_field(agent, "tools") || get_field(agent, :tools) || []

    # Extract metadata
    metadata = get_field(agent, "metadata") || get_field(agent, :metadata) || %{}
    classification = get_field(metadata, "classification") || get_field(metadata, :classification)
    authority = get_field(metadata, "authority") || get_field(metadata, :authority)
    specialization = get_field(metadata, "specialization") || get_field(metadata, :specialization)
    best_for = get_field(metadata, "best_for") || get_field(metadata, :best_for)

    %{
      id: id,
      name: name,
      version: version,
      roles: roles,
      capabilities: capabilities,
      description: description,
      tools: tools,
      classification: classification,
      authority: authority,
      specialization: specialization,
      best_for: best_for
    }
  end

  defp build_agent_header(agent_data) do
    filename = id_to_filename(agent_data.id)
    ["#### **#{String.upcase(agent_data.name)}** (`#{filename}`)"]
  end

  defp add_agent_metadata(lines, agent_data) do
    lines
    |> add_optional_field("**Classification**: ", agent_data.classification)
    |> add_optional_field("**Authority Level**: ", agent_data.authority)
    |> add_optional_field("**Specialization**: ", agent_data.specialization)
    |> add_optional_list("**Roles**: ", agent_data.roles)
  end

  defp add_agent_capabilities(lines, agent_data) do
    lines = add_capabilities_section(lines, agent_data.capabilities)
    lines = add_optional_list("**Tools Available**: ", agent_data.tools, lines, ", ")
    add_optional_field(lines, "**Description**:\n", agent_data.description, "\n")
  end

  defp add_agent_footer(lines, agent_data) do
    lines
    |> add_optional_field("**Best For**: ", agent_data.best_for, "\n")
    |> Kernel.++(["", "<!-- version: #{agent_data.version} -->"])
  end

  defp add_optional_field(lines, _prefix, nil), do: lines
  defp add_optional_field(lines, _prefix, ""), do: lines

  defp add_optional_field(lines, prefix, value, separator \\ "") do
    lines ++ [separator, "#{prefix}#{value}"]
  end

  defp add_optional_list(lines, _prefix, []), do: lines

  defp add_optional_list(lines, prefix, list) when is_list(lines) and is_list(list) do
    lines ++ ["#{prefix}#{Enum.join(list, ", ")}"]
  end

  defp add_optional_list(prefix, list, lines, separator) when is_binary(prefix) do
    add_optional_list(lines, prefix, list, separator)
  end

  defp add_optional_list(lines, prefix, list, separator) do
    lines ++ ["#{prefix}#{Enum.join(list, separator)}"]
  end

  defp add_capabilities_section(lines, []), do: lines

  defp add_capabilities_section(lines, capabilities) do
    lines_with_header = lines ++ ["", "**Capabilities**:"]
    cap_lines = Enum.map(capabilities, &"- #{format_capability(&1)}")
    lines_with_header ++ cap_lines
  end
end

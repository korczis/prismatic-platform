defmodule AppIde.AIAD.Scanner do
  @moduledoc """
  Scans and parses AIAD and Claude ecosystem files from the file system.

  Discovers agents, commands, policies, pipelines, patterns, workflows,
  protocols, and session contexts by scanning `.aiad/` and `.claude/`
  directories. Parses markdown frontmatter and YAML spec blocks to
  extract structured metadata.

  ## Supported Resource Types

  - `:agent` - `.aiad/agents/*.agent.md`
  - `:command` - `.aiad/commands/*.cmd.md`
  - `:policy` - `.aiad/policies/*.policy.md` and `.aiad/policies/*.md`
  - `:pipeline` - `.aiad/pipelines/*.pipe.md` and `.aiad/pipelines/*.pipeline.md`
  - `:pattern` - `.aiad/patterns/*.pattern.md` and `.aiad/patterns/*.library.md`
  - `:workflow` - `.claude/workflows/*.md`
  - `:protocol` - `.claude/protocols/*.md`
  - `:session_context` - `.claude/session-context/*.md`

  ## Usage

      {:ok, resources} = AppIde.AIAD.Scanner.scan_all("/path/to/project")
      {:ok, agents} = AppIde.AIAD.Scanner.scan_agents("/path/to/project")
  """

  require Logger

  @type resource_type ::
          :agent
          | :command
          | :policy
          | :pipeline
          | :pattern
          | :workflow
          | :protocol
          | :session_context

  @type resource :: %{
          id: String.t(),
          type: resource_type(),
          name: String.t(),
          path: String.t(),
          description: String.t(),
          metadata: map(),
          scanned_at: DateTime.t()
        }

  @type scan_result :: {:ok, [resource()]} | {:error, term()}

  @resource_configs %{
    agent: %{
      dir: ".aiad/agents",
      patterns: ["*.agent.md"],
      id_suffix: ".agent.md"
    },
    command: %{
      dir: ".aiad/commands",
      patterns: ["*.cmd.md"],
      id_suffix: ".cmd.md"
    },
    policy: %{
      dir: ".aiad/policies",
      patterns: ["*.policy.md", "*.md"],
      id_suffix: ".policy.md"
    },
    pipeline: %{
      dir: ".aiad/pipelines",
      patterns: ["*.pipe.md", "*.pipeline.md"],
      id_suffix: ".pipe.md"
    },
    pattern: %{
      dir: ".aiad/patterns",
      patterns: ["*.pattern.md", "*.library.md"],
      id_suffix: ".pattern.md"
    },
    workflow: %{
      dir: ".claude/workflows",
      patterns: ["*.md"],
      id_suffix: ".md"
    },
    protocol: %{
      dir: ".claude/protocols",
      patterns: ["*.md"],
      id_suffix: ".md"
    },
    session_context: %{
      dir: ".claude/session-context",
      patterns: ["*.md"],
      id_suffix: ".md"
    }
  }

  # -------------------------------------------------------------------------
  # Public API
  # -------------------------------------------------------------------------

  @doc """
  Scans all AIAD and Claude resources from the project root.

  Returns a flat list of all discovered resources across all types.
  """
  @spec scan_all(String.t()) :: scan_result()
  def scan_all(project_root) do
    results =
      resource_types()
      |> Enum.flat_map(fn type ->
        case scan_type(project_root, type) do
          {:ok, resources} -> resources
          {:error, _reason} -> []
        end
      end)

    {:ok, results}
  end

  @doc """
  Scans resources of a specific type from the project root.
  """
  @spec scan_type(String.t(), resource_type()) :: scan_result()
  def scan_type(project_root, type) when is_atom(type) do
    case Map.get(@resource_configs, type) do
      nil ->
        {:error, {:unknown_resource_type, type}}

      config ->
        dir_path = Path.join(project_root, config.dir)

        if File.dir?(dir_path) do
          resources =
            config.patterns
            |> Enum.flat_map(fn pattern ->
              dir_path
              |> Path.join(pattern)
              |> Path.wildcard()
            end)
            |> Enum.uniq()
            |> Enum.map(fn file_path -> parse_resource(file_path, type, config) end)
            |> Enum.reject(&is_nil/1)

          {:ok, resources}
        else
          {:ok, []}
        end
    end
  end

  @doc """
  Scans agents from the project root.
  """
  @spec scan_agents(String.t()) :: scan_result()
  def scan_agents(project_root), do: scan_type(project_root, :agent)

  @doc """
  Scans commands from the project root.
  """
  @spec scan_commands(String.t()) :: scan_result()
  def scan_commands(project_root), do: scan_type(project_root, :command)

  @doc """
  Scans policies from the project root.
  """
  @spec scan_policies(String.t()) :: scan_result()
  def scan_policies(project_root), do: scan_type(project_root, :policy)

  @doc """
  Scans pipelines from the project root.
  """
  @spec scan_pipelines(String.t()) :: scan_result()
  def scan_pipelines(project_root), do: scan_type(project_root, :pipeline)

  @doc """
  Scans patterns from the project root.
  """
  @spec scan_patterns(String.t()) :: scan_result()
  def scan_patterns(project_root), do: scan_type(project_root, :pattern)

  @doc """
  Scans workflows from the project root.
  """
  @spec scan_workflows(String.t()) :: scan_result()
  def scan_workflows(project_root), do: scan_type(project_root, :workflow)

  @doc """
  Scans protocols from the project root.
  """
  @spec scan_protocols(String.t()) :: scan_result()
  def scan_protocols(project_root), do: scan_type(project_root, :protocol)

  @doc """
  Scans session contexts from the project root.
  """
  @spec scan_session_contexts(String.t()) :: scan_result()
  def scan_session_contexts(project_root), do: scan_type(project_root, :session_context)

  @doc """
  Returns the list of supported resource types.
  """
  @spec resource_types() :: [resource_type()]
  def resource_types, do: Map.keys(@resource_configs)

  @doc """
  Parses a single file and returns its resource representation.
  """
  @spec parse_file(String.t(), resource_type()) :: resource() | nil
  def parse_file(file_path, type) do
    config = Map.get(@resource_configs, type, %{id_suffix: ".md"})
    parse_resource(file_path, type, config)
  end

  # -------------------------------------------------------------------------
  # Parsing
  # -------------------------------------------------------------------------

  defp parse_resource(file_path, type, config) do
    case File.read(file_path) do
      {:ok, content} ->
        filename = Path.basename(file_path)
        id = derive_id(filename, config)
        {name, description, metadata} = extract_metadata(content, type)

        %{
          id: id,
          type: type,
          name: name || id,
          path: file_path,
          description: description || "",
          metadata: metadata,
          scanned_at: DateTime.utc_now()
        }

      {:error, :enoent} ->
        # Optional/transient files (e.g. session-context/LATEST_SESSION.md created lazily)
        # don't deserve a warning — debug-level so an operator can opt in if needed.
        Logger.debug("[AppIde.AIAD.Scanner] Missing #{file_path}")
        nil

      {:error, reason} ->
        Logger.warning("[AppIde.AIAD.Scanner] Failed to read #{file_path}: #{inspect(reason)}")

        nil
    end
  end

  defp derive_id(filename, config) do
    suffix = Map.get(config, :id_suffix, ".md")

    filename
    |> String.replace_suffix(suffix, "")
    |> String.replace_suffix(".md", "")
  end

  defp extract_metadata(content, type) do
    name = extract_name(content)
    description = extract_description(content, type)
    spec_metadata = extract_spec_block(content, type)
    header_metadata = extract_header_metadata(content)

    metadata = Map.merge(header_metadata, spec_metadata)

    {name, description, metadata}
  end

  @doc false
  @spec extract_name(String.t()) :: String.t() | nil
  def extract_name(content) do
    case Regex.run(~r/^#\s+(.+?)$/m, content) do
      [_, name] -> String.trim(name)
      _ -> nil
    end
  end

  @doc false
  @spec extract_description(String.t(), resource_type()) :: String.t() | nil
  def extract_description(content, _type) do
    case Regex.run(~r/## Description\s*\n\s*(.+?)$/m, content) do
      [_, desc] ->
        String.trim(desc)

      _ ->
        case Regex.run(~r/## Purpose\s*\n\s*(.+?)$/m, content) do
          [_, purpose] -> String.trim(purpose)
          _ -> extract_first_paragraph(content)
        end
    end
  end

  defp extract_first_paragraph(content) do
    lines = String.split(content, "\n")

    lines
    |> Enum.drop_while(&(String.trim(&1) == "" or String.starts_with?(String.trim(&1), "#")))
    |> Enum.take_while(&(String.trim(&1) != ""))
    |> Enum.map(&String.trim/1)
    |> Enum.join(" ")
    |> case do
      "" -> nil
      paragraph -> String.slice(paragraph, 0, 300)
    end
  end

  defp extract_spec_block(content, type) do
    spec_key = spec_key_for_type(type)

    case Regex.run(
           ~r/`#{spec_key}\s+yaml\s+#{spec_key}:\s*(.+?)`/s,
           content
         ) do
      [_, yaml_content] ->
        parse_yaml_like(yaml_content)

      _ ->
        %{}
    end
  end

  defp spec_key_for_type(:agent), do: "agent-spec"
  defp spec_key_for_type(:command), do: "command-spec"
  defp spec_key_for_type(:pipeline), do: "pipeline-spec"
  defp spec_key_for_type(_), do: "spec"

  defp extract_header_metadata(content) do
    metadata = %{}

    metadata =
      case Regex.run(~r/\*\*Version\*\*:\s*(.+?)(?:\s*\*\*|\s*$)/m, content) do
        [_, version] -> Map.put(metadata, :version, String.trim(version))
        _ -> metadata
      end

    metadata =
      case Regex.run(~r/\*\*Status\*\*:\s*(.+?)(?:\s*\*\*|\s*$)/m, content) do
        [_, status] -> Map.put(metadata, :status, String.trim(status))
        _ -> metadata
      end

    metadata =
      case Regex.run(~r/\*\*Category\*\*:\s*(.+?)(?:\s*\*\*|\s*$)/m, content) do
        [_, category] -> Map.put(metadata, :category, String.trim(category))
        _ -> metadata
      end

    metadata =
      case Regex.run(~r/\*\*Priority\*\*:\s*(.+?)(?:\s*\*\*|\s*$)/m, content) do
        [_, priority] -> Map.put(metadata, :priority, String.trim(priority))
        _ -> metadata
      end

    metadata =
      case Regex.run(~r/\*\*Agent ID\*\*:\s*`([^`]+)`/m, content) do
        [_, agent_id] -> Map.put(metadata, :agent_id, agent_id)
        _ -> metadata
      end

    metadata =
      case Regex.run(~r/\*\*Hierarchy\s*Level\*\*:\s*(.+?)(?:\s*\*\*|\s*$)/m, content) do
        [_, level] -> Map.put(metadata, :hierarchy_level, String.trim(level))
        _ -> metadata
      end

    metadata =
      case Regex.run(~r/\*\*Type\*\*:\s*(.+?)(?:\s*\*\*|\s*$)/m, content) do
        [_, type_str] -> Map.put(metadata, :agent_type, String.trim(type_str))
        _ -> metadata
      end

    metadata
  end

  @doc false
  @spec parse_yaml_like(String.t()) :: map()
  def parse_yaml_like(content) do
    metadata = %{}

    metadata =
      case Regex.run(~r/id:\s*"([^"]+)"/, content) do
        [_, id] ->
          Map.put(metadata, :spec_id, String.trim(id))

        _ ->
          case Regex.run(~r/id:\s*(\S+)/, content) do
            [_, id] -> Map.put(metadata, :spec_id, String.trim(id))
            _ -> metadata
          end
      end

    metadata =
      case Regex.run(~r/version:\s*"([^"]+)"/, content) do
        [_, version] ->
          Map.put(metadata, :spec_version, String.trim(version))

        _ ->
          case Regex.run(~r/version:\s*(\S+)/, content) do
            [_, version] -> Map.put(metadata, :spec_version, String.trim(version))
            _ -> metadata
          end
      end

    metadata =
      case Regex.run(~r/name:\s*"([^"]+)"/, content) do
        [_, name] ->
          Map.put(metadata, :spec_name, String.trim(name))

        _ ->
          case Regex.run(~r/name:\s*(\S+)/, content) do
            [_, name] -> Map.put(metadata, :spec_name, String.trim(name))
            _ -> metadata
          end
      end

    metadata =
      case Regex.run(~r/tier:\s*"([^"]+)"/, content) do
        [_, tier] ->
          Map.put(metadata, :tier, String.trim(tier))

        _ ->
          case Regex.run(~r/tier:\s*(\S+)/, content) do
            [_, tier] -> Map.put(metadata, :tier, String.trim(tier))
            _ -> metadata
          end
      end

    metadata =
      case Regex.run(~r/category:\s*"([^"]+)"/, content) do
        [_, category] ->
          Map.put(metadata, :spec_category, String.trim(category))

        _ ->
          case Regex.run(~r/category:\s*(\S+)/, content) do
            [_, category] -> Map.put(metadata, :spec_category, String.trim(category))
            _ -> metadata
          end
      end

    metadata =
      case Regex.run(~r/model:\s*"([^"]+)"/, content) do
        [_, model] ->
          Map.put(metadata, :model, String.trim(model))

        _ ->
          case Regex.run(~r/model:\s*(\S+)/, content) do
            [_, model] -> Map.put(metadata, :model, String.trim(model))
            _ -> metadata
          end
      end

    # Extract tools list
    metadata =
      case Regex.run(~r/tools:\s*\[([^\]]+)\]/, content) do
        [_, tools_str] ->
          tools =
            tools_str
            |> String.split(",")
            |> Enum.map(&String.trim/1)

          Map.put(metadata, :tools, tools)

        _ ->
          metadata
      end

    # Extract domains
    metadata =
      case Regex.scan(~r/domains:\s*\n((?:\s*-\s*.+\n?)+)/, content) do
        [[_, domains_block]] ->
          domains =
            domains_block
            |> String.split("\n")
            |> Enum.map(fn line ->
              line
              |> String.replace(~r/^\s*-\s*"?/, "")
              |> String.replace(~r/"?\s*$/, "")
              |> String.trim()
            end)
            |> Enum.reject(&(&1 == ""))

          Map.put(metadata, :domains, domains)

        _ ->
          metadata
      end

    metadata
  end
end

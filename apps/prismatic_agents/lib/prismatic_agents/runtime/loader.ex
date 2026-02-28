defmodule PrismaticAgents.Runtime.Loader do
  @moduledoc """
  Loads agent specifications from `.claude/agents/` directory.

  Parses agent markdown files and registers them in the system.
  Supports:
  - Automatic agent discovery from filesystem
  - Markdown-based agent specifications
  - Agent hierarchy and relationships
  - Dynamic agent registration

  ## Agent Specification Format

  Agent specs are defined in `.claude/agents/*.md` files with metadata:

  ```markdown
  ---
  id: osint_specialist
  type: intelligence
  capabilities: [osint, data_analysis, web_scraping]
  config:
    max_concurrent_tasks: 5
    timeout: 300000
  ---

  # OSINT Specialist

  Expert agent for open source intelligence gathering...
  ```

  ## Examples

      # Load all agent specs
      {:ok, count} = Loader.load_all_agents()

      # Load specific agent
      {:ok, spec} = Loader.load_agent_spec("osint_specialist")

      # Parse agent file
      {:ok, spec} = Loader.parse_agent_file("path/to/agent.md")
  """

  require Logger

  @agents_directory ".claude/agents"

  ## Public API

  @doc """
  Loads all agent specifications from the `.claude/agents/` directory.

  Returns the count of successfully loaded agents.

  ## Examples

      # Load all agents
      {:ok, count} = PrismaticAgents.Runtime.Loader.load_all_agents()
      # count > 100

  """
  @spec load_all_agents() :: {:ok, non_neg_integer()} | {:error, term()}
  def load_all_agents do
    Logger.info("Loading agent specifications from #{@agents_directory}")

    case find_agent_files() do
      {:ok, files} ->
        results =
          files
          |> Enum.map(&load_and_register_agent/1)
          |> Enum.filter(&match?({:ok, _}, &1))

        success_count = length(results)

        Logger.info("Successfully loaded #{success_count} agent specifications")
        {:ok, success_count}

      {:error, reason} ->
        Logger.error("Failed to find agent files: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Loads a specific agent specification by ID.

  ## Examples

      # Load specific agent
      {:ok, spec} = PrismaticAgents.Runtime.Loader.load_agent_spec("osint_specialist")
      # spec.id == "osint_specialist"

  """
  @spec load_agent_spec(String.t()) :: {:ok, map()} | {:error, term()}
  def load_agent_spec(agent_id) do
    case find_agent_file(agent_id) do
      {:ok, file_path} ->
        parse_agent_file(file_path)

      {:error, :not_found} ->
        {:error, {:agent_not_found, agent_id}}

      {:error, :agents_directory_not_found} = error ->
        error
    end
  end

  @doc """
  Parses an agent markdown file and returns the specification.

  ## Examples

      # Parse agent file
      {:ok, spec} = PrismaticAgents.Runtime.Loader.parse_agent_file(".claude/agents/osint.md")
      # spec.type == "intelligence"

  """
  @spec parse_agent_file(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_agent_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        parse_agent_content(content, file_path)

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Reloads all agent specifications.

  Useful for development when agent specs are updated.

  ## Examples

      # Reload all agents
      {:ok, count} = PrismaticAgents.Runtime.Loader.reload_all_agents()

  """
  @spec reload_all_agents() :: {:ok, non_neg_integer()} | {:error, term()}
  def reload_all_agents do
    Logger.info("Reloading all agent specifications")
    load_all_agents()
  end

  ## Private Functions

  defp find_agent_files do
    # In umbrella projects, find the umbrella root directory
    agents_path = find_agents_directory()

    case agents_path do
      {:ok, path} when is_binary(path) ->
        # Recursively find all .md files in agents directory and subdirectories
        files = find_agent_files_recursive(path)

        Logger.info("Found #{length(files)} agent files in #{path}")
        {:ok, files}

      {:error, :not_found} ->
        Logger.warning("Agents directory not found in any expected location")
        {:error, :agents_directory_not_found}
    end
  end

  # Find agents directory in umbrella project or standalone project
  defp find_agents_directory do
    cwd = File.cwd!()

    # Try various possible locations for umbrella projects
    possible_paths = [
      # Umbrella root (when running from umbrella root)
      Path.join(cwd, @agents_directory),
      # Umbrella root (when running from apps/*)
      Path.join([cwd, "..", "..", @agents_directory]),
      # Umbrella root (when running from _build)
      Path.join([cwd, "..", "..", "..", @agents_directory])
    ]

    # Normalize paths and find first existing directory
    possible_paths
    |> Enum.map(&Path.expand/1)
    |> Enum.uniq()
    |> Enum.find(fn path ->
      File.dir?(path) && path =~ ~r/\.claude\/agents$/
    end)
    |> case do
      nil -> {:error, :not_found}
      path -> {:ok, path}
    end
  end

  defp find_agent_files_recursive(directory) do
    # Use git ls-tree for O(1) indexed lookup instead of O(n) filesystem traversal
    # Convert absolute path to relative path from repo root for git command
    repo_root = find_git_root(directory)
    relative_path = Path.relative_to(directory, repo_root)

    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", "#{relative_path}/"],
           cd: repo_root,
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(&Path.join(repo_root, &1))
        |> Enum.filter(&is_agent_spec_file?/1)

      {_error, _exit_code} ->
        # Fallback to filesystem traversal if git command fails
        # (e.g., untracked files, not a git repo)
        find_agent_files_filesystem(directory)
    end
  end

  # Fallback filesystem-based search for non-git scenarios
  defp find_agent_files_filesystem(directory) do
    # Get all .md files in current directory
    current_files =
      directory
      # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".md"))
      |> Enum.map(&Path.join(directory, &1))
      |> Enum.filter(&File.regular?/1)
      |> Enum.filter(&is_agent_spec_file?/1)

    # Get all subdirectories
    subdirs =
      directory
      # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
      |> File.ls!()
      |> Enum.map(&Path.join(directory, &1))
      |> Enum.filter(&File.dir?/1)

    # Recursively get files from subdirectories
    subdir_files =
      subdirs
      |> Enum.flat_map(&find_agent_files_filesystem/1)

    current_files ++ subdir_files
  rescue
    _ -> []
  end

  # Find git repository root directory
  defp find_git_root(directory) do
    case System.cmd("git", ["rev-parse", "--show-toplevel"], cd: directory, stderr_to_stdout: true) do
      {output, 0} -> String.trim(output)
      {_error, _exit_code} -> directory
    end
  end

  defp is_agent_spec_file?(file_path) do
    # Exclude non-agent files (documentation, guides, templates, etc.)
    basename = Path.basename(file_path)

    # Exclude files that are clearly not agent specifications
    not Enum.any?(
      [
        # Documentation files
        "README",
        "GUIDE",
        "INDEX",
        "CATALOG",
        "TEMPLATE",
        "_MIGRATION",

        # Registry and meta files
        "REGISTRY",
        "FRONTMATTER",
        "STANDARD",

        # Architecture and planning docs
        "ARCHITECTURE",
        "DEPLOYMENT",
        "OPTIMIZATION",
        "COORDINATION",
        "IMPLEMENTATION",

        # Completion and status files
        "COMPLETION",
        "SUMMARY",
        "PHASE",
        "SPECIFICATION",

        # Mendel-specific docs (not agent specs)
        "MENDEL_DEPLOYMENT_GUIDE",
        "MENDEL_FILES_INDEX"
      ],
      fn excluded_pattern ->
        String.contains?(String.upcase(basename), excluded_pattern)
      end
    )
  end

  defp find_agent_file(agent_id) do
    case find_agent_files() do
      {:ok, files} ->
        # Try to find file matching agent_id
        matching_file =
          Enum.find(files, fn file ->
            # Extract filename without extension
            filename =
              Path.basename(file, ".md")
              |> String.downcase()
              |> String.replace(~r/[^a-z0-9_]/, "_")

            agent_id_normalized =
              agent_id
              |> String.downcase()
              |> String.replace(~r/[^a-z0-9_]/, "_")

            filename == agent_id_normalized or
              String.contains?(filename, agent_id_normalized)
          end)

        case matching_file do
          nil -> {:error, :not_found}
          file -> {:ok, file}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp load_and_register_agent(file_path) do
    case parse_agent_file(file_path) do
      {:ok, spec} ->
        # Start the agent process under DynamicSupervisor for production stability
        case start_agent_supervised(spec) do
          {:ok, pid} ->
            Logger.info("Started agent process: #{spec.id} (pid: #{inspect(pid)})")
            {:ok, spec}
          {:error, reason} ->
            Logger.error("Failed to start agent process for #{spec.id}: #{inspect(reason)}")
            {:error, {:agent_start_failed, spec.id, reason}}
        end

      {:error, reason} ->
        Logger.warning("Failed to load agent from #{file_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Dynamically registers and starts a new agent at runtime.

  Returns {:ok, pid} on success, {:error, reason} on failure.
  """
  @spec register_agent(map()) :: {:ok, pid()} | {:error, term()}
  def register_agent(agent_spec) do
    start_agent_supervised(agent_spec)
  end

  @doc """
  Deregisters and stops an agent by ID at runtime.

  Returns :ok on success, {:error, reason} on failure.
  """
  @spec deregister_agent(String.t()) :: :ok | {:error, term()}
  def deregister_agent(agent_id) do
    case PrismaticAgents.Registry.lookup_agent(agent_id) do
      {:ok, pid} ->
        DynamicSupervisor.terminate_child(PrismaticAgents.DynamicSupervisor, pid)
        PrismaticAgents.Registry.unregister_agent(agent_id)
        :ok
      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  defp start_agent_supervised(agent_spec) do
    DynamicSupervisor.start_child(
      PrismaticAgents.DynamicSupervisor,
      {PrismaticAgents.Runtime.Agent, agent_spec}
    )
  end

  defp parse_agent_content(content, file_path) do
    # Parse YAML frontmatter if present
    case extract_frontmatter(content) do
      {:ok, metadata, _body} ->
        # Build agent spec from metadata
        spec = build_agent_spec(metadata, file_path)
        {:ok, spec}

      {:error, :no_frontmatter} ->
        # Try to infer spec from filename
        spec = infer_spec_from_filename(file_path)
        {:ok, spec}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_frontmatter(content) do
    # Check for YAML frontmatter (--- at start)
    case String.split(content, ~r/^---\s*$/m, parts: 3) do
      ["", yaml_content, body] ->
        # Parse YAML metadata
        case parse_yaml(yaml_content) do
          {:ok, metadata} -> {:ok, metadata, body}
          {:error, reason} -> {:error, reason}
        end

      _other ->
        {:error, :no_frontmatter}
    end
  end

  defp parse_yaml(yaml_content) do
    # Simple YAML parsing for agent metadata
    # In production, would use a proper YAML library like :yamerl or :yaml_elixir
    # For now, use simple key: value parsing

    try do
      metadata =
        yaml_content
        |> String.split("\n")
        |> Enum.reduce(%{}, fn line, acc ->
          case String.split(line, ":", parts: 2) do
            [key, value] ->
              # SAFETY: Keep frontmatter keys as strings to prevent atom exhaustion
              # from arbitrary agent spec files
              key = String.trim(key)  # Keep as string - SAFE
              value = String.trim(value)
              Map.put(acc, key, parse_yaml_value(value))

            _ ->
              acc
          end
        end)

      {:ok, metadata}
    rescue
      error -> {:error, {:yaml_parse_error, error}}
    end
  end

  defp parse_yaml_value(value) do
    cond do
      # Check if it's a list: [item1, item2, item3]
      String.starts_with?(value, "[") and String.ends_with?(value, "]") ->
        value
        |> String.trim_leading("[")
        |> String.trim_trailing("]")
        |> String.split(",")
        |> Enum.map(&String.trim/1)

      # Check if it's a number
      Regex.match?(~r/^\d+$/, value) ->
        String.to_integer(value)

      # Check if it's a boolean
      value in ["true", "false"] ->
        value == "true"

      # Otherwise, keep as string
      true ->
        value
    end
  end

  defp build_agent_spec(metadata, _file_path) do
    %{
      id: Map.get(metadata, :id, generate_id_from_metadata(metadata)),
      type: Map.get(metadata, :type, "general"),
      capabilities: Map.get(metadata, :capabilities, []),
      config: Map.get(metadata, :config, %{}),
      metadata: Map.drop(metadata, [:id, :type, :capabilities, :config])
    }
  end

  defp generate_id_from_metadata(metadata) do
    # Generate ID from name or other metadata
    case Map.get(metadata, :name) do
      nil ->
        "agent_#{:rand.uniform(1000000)}"

      name ->
        name
        |> String.downcase()
        |> String.replace(~r/[^a-z0-9_]/, "_")
    end
  end

  defp infer_spec_from_filename(file_path) do
    # Extract agent ID from filename
    agent_id =
      Path.basename(file_path, ".md")
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9_]/, "_")

    %{
      id: agent_id,
      type: "general",
      capabilities: [],
      config: %{},
      metadata: %{source_file: file_path}
    }
  end
end
